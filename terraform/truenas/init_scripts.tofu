# Fan speeds are set at boot. The script itself lives on the NAS (/root/set-fans.sh) and is not managed here.
resource "truenas_init_shutdown_script" "fan_speeds" {
  comment = "Set Fan Speeds"
  type    = "COMMAND"
  when    = "POSTINIT"
  command = "bash /root/set-fans.sh"
  enabled = true
  timeout = 10
}
