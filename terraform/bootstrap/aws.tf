provider "aws" {
  region = "ca-west-1"
}

data "aws_caller_identity" "whoami" {
}

resource "aws_iam_user" "sudo" {
  name = "sudo"
}

data "aws_iam_policy" "sudo" {
  name = "AdministratorAccess"
}

resource "aws_iam_user_policy_attachment" "sudo" {
  for_each = {
    (aws_iam_user.sudo.name) = data.aws_iam_policy.sudo.arn
  }
  user       = each.key
  policy_arn = each.value
}

resource "aws_iam_access_key" "pgp" {
  for_each = toset([aws_iam_user.sudo.name])
  user     = each.key
}

locals {
  encrypted_files = merge([
    for name, key in aws_iam_access_key.pgp : {
      "aws.${name}.env.ini" = <<-INI
        [${name}]
        aws_access_key_id = ${key.id}
        aws_secret_access_key = ${key.secret}
      INI
      "aws.${name}.env"     = <<-ENV
        export -- AWS_ACCESS_KEY_ID='${key.id}'
        export -- AWS_SECRET_ACCESS_KEY='${key.secret}'
      ENV
    }
  ]...)
}

output "aws" {
  value = {
    iam = {
      whoami = data.aws_caller_identity.whoami.arn
      sudo   = aws_iam_user.sudo.arn
    }
    keys = {
      for key, access_key in aws_iam_access_key.pgp :
      key => access_key.id
    }
  }
}
