locals {
  encrypted_files = merge(local.ini_files, local.smtp_files)
}
