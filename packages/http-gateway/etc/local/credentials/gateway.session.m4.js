export default Buffer.from(
  "m5_esyscmd([head -c 32 /dev/urandom | base64 -w0])",
  "base64",
)
