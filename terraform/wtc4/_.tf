terraform {
  required_version = ">= 0"
  required_providers {
    functions = {
      source  = "registry.terraform.io/ms-jpq/functions"
      version = ">= 0"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 7"
    }
  }
}

terraform {
  backend "s3" {
    bucket                   = "kfc-tfstate"
    encrypt                  = true
    key                      = "wtc4.json"
    profile                  = "sudo"
    region                   = "ca-west-1"
    shared_credentials_files = ["../../.facts/terraform/aws.sudo.env.ini"]
    use_lockfile             = true
  }
}
