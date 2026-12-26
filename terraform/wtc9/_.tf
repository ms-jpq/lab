terraform {
  required_version = ">= 0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2"
    }
  }
}

terraform {
  backend "s3" {
    bucket                   = "kfc-tfstate"
    encrypt                  = true
    key                      = "wtc9.json"
    profile                  = "sudo"
    region                   = "ca-west-1"
    shared_credentials_files = ["../../.facts/terraform/aws.sudo.env.ini"]
    use_lockfile             = true
  }
}
