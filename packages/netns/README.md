# Network Namespace Startup

```text
1-netns@
    |
    +--> ENV_NETNS_PROVIDER --> 1-netns-move@ --+
    |                                           +--> 1-vnet-link@ --+
    +--> 1-netns-networkd@ ---------------------+                   |
    |                                                               |
    +--> 1-netns-dns-tcp@ ------------------------------------------+--> ENV_NETNS_SERVICES
    |                                                               |
    +--> 1-netns-dns-udp@ ------------------------------------------+
```
