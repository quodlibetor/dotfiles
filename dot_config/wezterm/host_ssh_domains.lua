-- SSH domains that only make sense on some machines. chezmoi deploys this
-- file only to the hosts listed in .chezmoiignore; wezterm.lua loads it if
-- present, so hosts without it simply get no extra domains.
return {
  {
    -- Over Tailscale: `spidroin` in ~/.ssh/config resolves to its MagicDNS
    -- name, because its Wi-Fi drops ARP broadcasts and the LAN IP is flaky.
    name = "spidroin",
    remote_address = "spidroin",
    username = "brandon",
  },
}
