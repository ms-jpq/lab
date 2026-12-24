# Network Namespace Startup

```text
1-netns@
    |
    +--> PROVIDER_UNIT ---> 1-netns-move-%j@ ---+
    |                                           +--> 1-vnet-link-%j@ --+
    +--> 1-netns-networkd@ ---------------------+                      |
    |                                                                  |
    +--> 1-netns-dns-{tcp,udp}@ ---------------------------------------+--> ENV_NETNS_SERVICES
```
