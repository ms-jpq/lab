terraform {
  required_version = ">= 0"
  required_providers {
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
    bucket              = "kfc-tfstate"
    encrypt             = true
    key                 = "gcp.json"
    profile             = "sudo"
    region              = "ca-west-1"
    shared_config_files = ["../utils/aws.config"]
    use_lockfile        = true
  }
}
