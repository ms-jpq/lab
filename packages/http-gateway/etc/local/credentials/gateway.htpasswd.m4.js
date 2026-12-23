export default Buffer.from(
  "m5_esyscmd([base64 -w0 < machines/]m5_literal([ENV_MACHINE])[/etc/local/credentials/gateway.htpasswd])",
  "base64",
)
