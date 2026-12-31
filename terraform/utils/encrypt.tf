locals {
  encrypted_dir = "${path.module}/../../.encrypted/terraform"
}

data "external" "encrypt" {
  for_each = local.encrypted_files
  program  = ["${path.module}/../utils/encrypt.sh", "${local.encrypted_dir}/${each.key}.asc"]
  query = {
    content = each.value
  }
}

resource "local_sensitive_file" "encrypted" {
  for_each        = data.external.encrypt
  filename        = "${local.encrypted_dir}/${each.key}.asc"
  content         = each.value.result.ciphertext
  file_permission = "0600"
}
