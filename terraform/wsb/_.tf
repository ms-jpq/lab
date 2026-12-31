terraform {
  required_version = ">= 0"
  required_providers {
    functions = {
      source  = "registry.terraform.io/ms-jpq/functions"
      version = ">= 0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6"
    }
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 7"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2"
    }
  }
}

terraform {
  backend "s3" {
    bucket                   = "kfc-tfstate"
    encrypt                  = true
    key                      = "wsb.json"
    profile                  = "sudo"
    region                   = "ca-west-1"
    shared_credentials_files = ["../../.facts/terraform/aws.sudo.env.ini"]
    use_lockfile             = true
  }
}
