#!/usr/bin/env python3
"""PreToolUse Bash hook: redirect bulk `aws s3` listing/downloading to s3glob.

The s3glob skill rarely triggers on its own, so this denies the aws call and
names the equivalent s3glob command. Caught:

  - `aws s3 ls <path>`                       (bare `aws s3 ls` lists buckets: allowed)
  - `aws s3 cp|mv --recursive s3://... <local>`
  - `aws s3 sync s3://... <local>`
  - `aws s3api list-objects[-v2]`

Single-key `aws s3 cp`, uploads, and s3->s3 copies are left alone. Prefixing
the command with `S3GLOB_SKIP=1` bypasses the hook for cases s3glob cannot
express.
"""
import json
import re
import shlex
import sys

# Shell operators that start a new command position.
SPLIT = re.compile(r"\|\||&&|[|;&\n()]|\$\(|`")

ENV_ASSIGN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
WRAPPERS = {"sudo", "command", "env", "nohup", "time", "exec", "builtin"}

# aws global options that consume the following token.
AWS_VALUE_OPTS = {
    "--profile", "--region", "--endpoint-url", "--output", "--query",
    "--color", "--ca-bundle", "--cli-read-timeout", "--cli-connect-timeout",
    "--cli-binary-format",
}

# aws s3 subcommand options that consume the following token.
S3_VALUE_OPTS = AWS_VALUE_OPTS | {
    "--include", "--exclude", "--acl", "--grants", "--sse", "--sse-c",
    "--sse-c-key", "--sse-kms-key-id", "--sse-c-copy-source",
    "--sse-c-copy-source-key", "--storage-class", "--website-redirect",
    "--content-type", "--cache-control", "--content-disposition",
    "--content-encoding", "--content-language", "--expires", "--metadata",
    "--metadata-directive", "--expected-size", "--page-size",
    "--request-payer", "--source-region", "--checksum-mode",
    "--checksum-algorithm", "--copy-props",
}


def tokenize(segment):
    try:
        return shlex.split(segment)
    except ValueError:
        return segment.split()


def aws_invocations(cmd):
    """Yield (env_assignments, tokens_after_aws) for each `aws` in command position."""
    for segment in SPLIT.split(cmd):
        tokens = tokenize(segment.strip())
        env = {}
        i = 0
        while i < len(tokens):
            tok = tokens[i]
            if ENV_ASSIGN.match(tok):
                k, _, v = tok.partition("=")
                env[k] = v
            elif tok not in WRAPPERS:
                break
            i += 1
        if i < len(tokens) and tokens[i].rsplit("/", 1)[-1] == "aws":
            yield env, tokens[i + 1:]


def split_args(tokens, value_opts):
    """Return (positionals, {option: value-or-True})."""
    positionals, opts = [], {}
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if tok.startswith("--"):
            name, eq, val = tok.partition("=")
            if eq:
                opts[name] = val
            elif name in value_opts and i + 1 < len(tokens):
                opts[name] = tokens[i + 1]
                i += 1
            else:
                opts[name] = True
        else:
            positionals.append(tok)
        i += 1
    return positionals, opts


def strip_s3(uri):
    return uri[len("s3://"):] if uri.startswith("s3://") else uri


def glob_under(uri, recursive):
    """`s3://b/p/` -> `b/p/**` (or `b/p/*`)."""
    path = strip_s3(uri)
    if not path.endswith("/"):
        path += "/"
    return path + ("**" if recursive else "*")


def s3glob_prefix(opts):
    """Carry aws global options over to the s3glob invocation."""
    env, flags = "", []
    if isinstance(opts.get("--profile"), str):
        env = f"AWS_PROFILE={opts['--profile']} "
    if isinstance(opts.get("--region"), str):
        flags.append(f"-r {opts['--region']}")
    if opts.get("--no-sign-request"):
        flags.append("--no-sign-request")
    return env, (" ".join(flags) + " ") if flags else ""


def suggestion(tokens):
    """Return a suggested s3glob command, or None if this aws call is fine."""
    # Peel global options off the front to find `<service> <operation>`.
    positionals, global_opts = split_args(tokens, AWS_VALUE_OPTS)
    if len(positionals) < 2:
        return None
    service, op = positionals[0], positionals[1]
    after_op = tokens[tokens.index(op, tokens.index(service) + 1) + 1:]

    if service == "s3":
        args, opts = split_args(after_op, S3_VALUE_OPTS)
        opts = {**global_opts, **opts}
        env, flags = s3glob_prefix(opts)
        if op == "ls":
            if not args:
                return None  # bucket listing
            recursive = bool(opts.get("--recursive"))
            pat = glob_under(args[0], recursive)
            return f'{env}s3glob {flags}ls "{pat}"'
        if (op in ("cp", "mv") and opts.get("--recursive")) or op == "sync":
            if len(args) < 2:
                return None
            src, dst = args[0], args[1]
            if not src.startswith("s3://") or dst.startswith("s3://"):
                return None  # upload or s3->s3: s3glob does not do these
            pat = glob_under(src, True)
            return f'{env}s3glob {flags}dl "{pat}" {shlex.quote(dst)}'
        return None

    if service == "s3api" and op in ("list-objects", "list-objects-v2"):
        _, opts = split_args(after_op, S3_VALUE_OPTS | {"--bucket", "--prefix", "--delimiter"})
        opts = {**global_opts, **opts}
        env, flags = s3glob_prefix(opts)
        bucket = opts.get("--bucket") if isinstance(opts.get("--bucket"), str) else "BUCKET"
        prefix = opts.get("--prefix") if isinstance(opts.get("--prefix"), str) else ""
        return f'{env}s3glob {flags}ls "{bucket}/{prefix}**"'

    return None


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        sys.exit(0)  # unparseable input: never block

    cmd = (payload.get("tool_input") or {}).get("command") or ""

    for env, tokens in aws_invocations(cmd):
        if env.get("S3GLOB_SKIP"):
            continue
        try:
            suggested = suggestion(tokens)
        except Exception:
            continue  # never block on a parse surprise
        if not suggested:
            continue
        reason = (
            "Use s3glob instead of the aws CLI for listing/downloading S3 "
            "objects -- it parallelizes prefix listing and filters by glob "
            "instead of scanning everything.\n"
            f"  Suggested: {suggested}\n"
            "Narrow the glob further when you can: replace `**` with explicit "
            "`*/*/...` segments when you know the key depth (more parallelism, "
            "less listing), and put literal/glob filters in the pattern instead "
            "of piping to grep. Load the `s3glob` skill for -f/--format, "
            "--stream, dl path modes, and parallelism tuning.\n"
            "If s3glob genuinely cannot express this operation, rerun the aws "
            "command prefixed with `S3GLOB_SKIP=1` and say why."
        )
        print(json.dumps({
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": reason,
            }
        }))
        sys.exit(0)

    sys.exit(0)


if __name__ == "__main__":
    main()
