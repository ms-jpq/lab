include "volumes";
include "secrets";
include "defaults";

stateful_claims
| secrets
| .[] | defaults
