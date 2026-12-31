locals {
  s2_users         = ["i6", "dev", "work"]
  smtp_users       = ["t2"]
  cloudwatch_users = ["otel-collector"]
}

data "aws_iam_policy_document" "s2" {
  statement {
    actions   = ["s3:*"]
    effect    = "Allow"
    resources = ["arn:aws:s3:::*"]
  }
  statement {
    actions = ["*"]
    effect  = "Deny"
    resources = flatten([
      for bucket in concat(local.s3_buckets, local.bastion_buckets) : [
        "arn:aws:s3:::${bucket}",
        "arn:aws:s3:::${bucket}/*"
    ]])
  }
}

data "aws_iam_policy_document" "smtp" {
  statement {
    actions   = ["ses:SendRawEmail"]
    effect    = "Allow"
    resources = ["*"]
  }
}

data "aws_iam_policy" "cloudwatch_ro" {
  name = "CloudWatchReadOnlyAccess"
}

locals {
  iam_policies = {
    s2            = { policy = data.aws_iam_policy_document.s2.json, users = local.s2_users }
    smtp          = { policy = data.aws_iam_policy_document.smtp.json, users = local.smtp_users }
    s2-debs       = { policy = data.aws_iam_policy_document.deb_bucket.json, users = local.s3_deb_users }
    cloudwatch-ro = { policy = data.aws_iam_policy.cloudwatch_ro.policy, users = local.cloudwatch_users }
  }
}

resource "aws_iam_policy" "iam" {
  for_each = local.iam_policies
  policy   = each.value.policy
}

locals {
  iam_users = concat([
    for key, val in local.iam_policies :
    [for user in val.users : "${key}-${user}"]
  ]...)
}

resource "aws_iam_user" "iam" {
  for_each = toset(local.iam_users)
  name     = each.key
}

resource "aws_iam_user_policy_attachment" "iam" {
  for_each = merge([
    for key, pol in aws_iam_policy.iam :
    {
      for user in local.iam_policies[key].users :
      aws_iam_user.iam["${key}-${user}"].name => pol.arn
    }
  ]...)
  user       = each.key
  policy_arn = each.value
}

resource "aws_iam_access_key" "iam" {
  for_each   = toset(local.iam_users)
  depends_on = [aws_iam_user.iam]
  user       = each.key
}

locals {
  ini_keys = merge(
    {
      for user in local.s2_users :
      user => { prefix = "s2", data = aws_iam_access_key.iam["s2-${user}"] }
    },
    {
      for user in local.s3_deb_users :
      user => { prefix = "s2", data = aws_iam_access_key.iam["s2-debs-${user}"] }
    },
    {
      for user in local.cloudwatch_users :
      user => { prefix = "cw", data = aws_iam_access_key.iam["cloudwatch-ro-${user}"] }
    }
  )

  smtp_keys = {
    for user in local.smtp_users :
    user => aws_iam_access_key.iam["smtp-${user}"]
  }

  ini_files = {
    for user, key in local.ini_keys :
    "${key.prefix}.${user}.env.ini" => <<-INI
      [${user}]
      aws_access_key_id = ${key.data.id}
      aws_secret_access_key = ${key.data.secret}
    INI
  }

  smtp_files = {
    for user, key in local.smtp_keys :
    "smtp.${user}.env.netrc" => <<-NETRC
      # https://docs.aws.amazon.com/ses/latest/dg/smtp-credentials.html#smtp-credentials-convert
      machine ${local.mail_srv}
        login ${key.id}
        password ${key.secret}
    NETRC
  }
}

output "aws_iam" {
  value = {
    for key, access_key in aws_iam_access_key.iam :
    key => access_key.id
  }
}
