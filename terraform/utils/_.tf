terraform {
  required_providers {
    external = {
      source  = "hashicorp/external"
      version = "~> 2"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2"
    }
  }
}

locals {
  encrypted_files = {}
}
