# System settings, declared at their live values.
resource "truenas_system_general" "this" {
  timezone = "Europe/Bucharest"
  kbdmap   = "us"
  # The UI and API are moving from eno1 (Management VLAN) to a second address on bond0 (Storage VLAN).
  ui_address        = ["10.0.0.245", "10.255.255.244"]
  ui_port           = 80
  ui_httpsport      = 443
  ui_httpsredirect  = true
  ui_httpsprotocols = ["TLSv1.2", "TLSv1.3"]
  ui_certificate    = truenas_certificate.ui.id

  # TrueNAS rejects a UI address that it does not have yet.
  depends_on = [truenas_network_interface.bond0]
}

resource "truenas_system_advanced" "this" {
  motd          = "Welcome to TrueNAS"
  consolemenu   = true
  serialconsole = false
  autotune      = false
  boot_scrub    = 7

  # Forward logs to victoria-logs on the admin cluster. Audit logs stay on the NAS.
  sysloglevel   = "F_INFO"
  syslog_audit  = false
  syslogservers = [{ host = "10.0.20.21:514", transport = "TCP" }]
}

resource "truenas_ssh_config" "this" {
  bindiface             = ["eno1"]
  tcpport               = 22
  tcpfwd                = false
  passwordauth          = true
  password_login_groups = ["truenas_admin"]
  weak_ciphers          = ["AES128-CBC", "NONE"]
}

resource "truenas_ntp_server" "this" {
  for_each = toset(["0.debian.pool.ntp.org", "1.debian.pool.ntp.org", "2.debian.pool.ntp.org"])

  address = each.key
  iburst  = true
  burst   = false
  prefer  = false
  minpoll = 6
  maxpoll = 10
}
