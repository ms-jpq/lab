locals {
  encrypted_files = merge(local.aws_files, local.gcp_files)
}
