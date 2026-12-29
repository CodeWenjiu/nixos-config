{ pkgs, injectRules }:
pkgs.runCommand "check-mihomo-rules" { nativeBuildInputs = [ pkgs.yq-go ]; } ''
  # A second path event must not rewrite the file or even change its metadata.
  checkProfile() {
    ${injectRules} "$1"
    local before
    before=$(stat -c '%i:%z' "$1")
    ${injectRules} "$1"
    test "$(stat -c '%i:%z' "$1")" = "$before"
  }

  cat > no-tun.yaml <<'YAML'
  mode: rule
  rules:
    - DOMAIN,example.org,PROXY
    - MATCH,REJECT
    - DOMAIN,api.noctalia.dev,DIRECT
    - DOMAIN,api.noctalia.dev,DIRECT
  YAML
  checkProfile no-tun.yaml
  yq -e '
    (has("tun") == false) and .mode == "rule" and
    .rules[0] == "DOMAIN,api.noctalia.dev,DIRECT" and
    ([.rules[] | select(. == "DOMAIN,api.noctalia.dev,DIRECT")] | length) == 1 and
    .rules[-2] == "DOMAIN,example.org,PROXY" and .rules[-1] == "MATCH,REJECT"
  ' no-tun.yaml

  cat > with-tun.yaml <<'YAML'
  tun:
    enable: false
    route-exclude-address: ["10.0.0.0/8", "192.200.0.0/24"]
  dns:
    fake-ip-filter: ["+.lan", "+.tailscale.io"]
  YAML
  checkProfile with-tun.yaml
  yq -e '
    .tun.enable == false and
    (.tun.route-exclude-address | length) == 3 and
    .tun.route-exclude-address[0] == "10.0.0.0/8" and
    .tun.route-exclude-address[2] == "2606:b740:49::/48" and
    (.dns.fake-ip-filter | length) == 3 and
    .dns.fake-ip-filter[0] == "+.lan" and .dns.fake-ip-filter[2] == "+.tailscale.com"
  ' with-tun.yaml
  touch "$out"
''
