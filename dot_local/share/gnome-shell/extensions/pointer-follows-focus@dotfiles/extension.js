// With sloppy focus-follows-mouse on Wayland, GNOME refocuses whatever
// window is under the pointer after a keyboard-driven change: closing the
// app switcher hands focus back to the window under the mouse, and a tiling
// move that slides the focused window out from under the pointer focuses
// the window left behind. Fix both by moving the pointer into the focused
// window whenever a different window is under it.

import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const BUTTONS =
    Clutter.ModifierType.BUTTON1_MASK |
    Clutter.ModifierType.BUTTON2_MASK |
    Clutter.ModifierType.BUTTON3_MASK;

// Windows that sloppy focus never moves to, so being under the pointer is
// harmless (desktop icons, the dock).
const IGNORED_TYPES = [Meta.WindowType.DESKTOP, Meta.WindowType.DOCK];

export default class PointerFollowsFocus extends Extension {
    enable() {
        this._window = null;
        this._idle = 0;
        global.display.connectObject(
            'notify::focus-window', () => this._trackFocus(), this);
        this._trackFocus();
    }

    disable() {
        global.display.disconnectObject(this);
        this._window?.disconnectObject(this);
        this._window = null;
        if (this._idle) {
            GLib.source_remove(this._idle);
            this._idle = 0;
        }
    }

    _trackFocus() {
        this._window?.disconnectObject(this);
        this._window = global.display.focus_window;
        this._window?.connectObject(
            'position-changed', () => this._queueSync(),
            'size-changed', () => this._queueSync(),
            this);
        this._queueSync();
    }

    // Coalesce the burst of signals from one move/resize into one check.
    _queueSync() {
        if (this._idle)
            return;
        this._idle = GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
            this._idle = 0;
            this._sync();
            return GLib.SOURCE_REMOVE;
        });
    }

    _sync() {
        const focus = global.display.focus_window;
        if (!focus)
            return;
        const [x, y, mods] = global.get_pointer();
        // A button is held during mouse drags and resizes; never warp then.
        if (mods & BUTTONS)
            return;
        const under = windowAt(x, y);
        if (!under || under === focus)
            return;
        // Move the least distance: to the nearest point inside the window,
        // inset from the edge so it doesn't land on the resize border. If
        // that point is covered by another window, use the center instead.
        const r = focus.get_frame_rect();
        let [tx, ty] = [
            nearest(x, r.x, r.width), nearest(y, r.y, r.height)];
        if (windowAt(tx, ty) !== focus)
            [tx, ty] = [r.x + r.width / 2, r.y + r.height / 2];
        const seat = global.stage.get_context().get_backend().get_default_seat();
        seat.warp_pointer(Math.round(tx), Math.round(ty));
    }
}

const EDGE_INSET = 24;

// The closest coordinate to v within [start, start + length), at least
// EDGE_INSET from either end (or the middle, for a very small window).
function nearest(v, start, length) {
    const inset = Math.min(EDGE_INSET, length / 2);
    return Math.min(Math.max(v, start + inset), start + length - inset);
}

// The topmost focusable window at (x, y) on the active workspace, or null.
function windowAt(x, y) {
    const workspace = global.workspace_manager.get_active_workspace();
    // get_window_actors() is in stacking order, bottom first.
    for (const actor of global.get_window_actors().reverse()) {
        const win = actor.meta_window;
        if (!win || win.minimized || win.is_hidden() ||
            win.is_override_redirect() ||
            IGNORED_TYPES.includes(win.get_window_type()) ||
            !win.located_on_workspace(workspace))
            continue;
        const r = win.get_frame_rect();
        if (x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height)
            return win;
    }
    return null;
}
