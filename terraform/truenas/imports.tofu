# Adoption of objects that already exist on the NAS. Safe to delete once an apply with it has gone through.

import {
  to = truenas_group.this["Home"]
  id = "110"
}

import {
  to = truenas_group.this["Homelab"]
  id = "115"
}

import {
  to = truenas_group.this["BehindGates"]
  id = "119"
}

import {
  to = truenas_group.this["terraform"]
  id = "123"
}

import {
  to = truenas_group.this["vlad"]
  id = "143"
}

import {
  to = truenas_group.this["truenas_mcp"]
  id = "145"
}

import {
  to = truenas_user.this["mirk"]
  id = "71"
}

import {
  to = truenas_user.this["bomkii"]
  id = "72"
}

import {
  to = truenas_user.this["svc-proxmox"]
  id = "76"
}

import {
  to = truenas_user.this["terraform"]
  id = "78"
}

import {
  to = truenas_user.this["vlad"]
  id = "96"
}

import {
  to = truenas_user.this["truenas_mcp"]
  id = "98"
}

import {
  to = truenas_acl_template.homelab
  id = "11"
}

import {
  to = truenas_cronjob.smart_test["SHORT"]
  id = "1"
}

import {
  to = truenas_cronjob.smart_test["LONG"]
  id = "2"
}

import {
  to = truenas_init_shutdown_script.fan_speeds
  id = "1"
}

import {
  to = truenas_system_general.this
  id = "system_general"
}

import {
  to = truenas_system_advanced.this
  id = "system_advanced"
}

import {
  to = truenas_ssh_config.this
  id = "ssh_config"
}

import {
  to = truenas_ntp_server.this["0.debian.pool.ntp.org"]
  id = "1"
}

import {
  to = truenas_ntp_server.this["1.debian.pool.ntp.org"]
  id = "2"
}

import {
  to = truenas_ntp_server.this["2.debian.pool.ntp.org"]
  id = "3"
}

import {
  to = truenas_acme_dns_authenticator.cloudflare
  id = "2"
}

import {
  to = truenas_certificate.ui
  id = "21"
}

import {
  to = truenas_mail.this
  id = "mail"
}

import {
  to = truenas_alert_service.email
  id = "2"
}

import {
  to = truenas_service.this["ssh"]
  id = "ssh"
}
