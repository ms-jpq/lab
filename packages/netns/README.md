# Network NS Startup

```text
1-netns@
    |
    +--> 1-netns-dns-tcp@ -----------------------+
    |                                            |
    +--> 1-netns-dns-udp@ -----------------------+--> 1-netns-route@ --> ENV_NETNS_SERVICES
    |                                            |
    +--> ENV_NETNS_PROVIDER --> 1-netns-move@ ---+
```
