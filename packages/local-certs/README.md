# Certificate Files Extensions

| Extension     | Contents                                                     | Visibility |
| ------------- | ------------------------------------------------------------ | ---------- |
| `.crt`        | An X.509 certificate binding a public key to an identity     | Public     |
| `.key`        | A private key or an OpenVPN symmetric key                    | Secret     |
| `.pem`        | A certificate followed by its private key in this repository | Secret     |
| `.pub`        | A standalone public key                                      | Public     |
| `.bundle.crt` | Multiple trusted CA certificates                             | Public     |

## Encryption suffixes

| Suffix  | Protection                      | Example                        |
| ------- | ------------------------------- | ------------------------------ |
| `.asc`  | GPG encryption with ASCII armor | `mtls.ca.pem.asc`              |
| `.age`  | age encryption for one machine  | `tls-crypt-v1-server.key.age`  |
| `.cred` | systemd credential encryption   | `tls-crypt-v2-server.key.cred` |
