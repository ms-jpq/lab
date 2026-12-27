def pod_spec: (.spec.template // .spec.jobTemplate.spec.template).spec;

def containers: .containers[]?, .initContainers[]?;

def service_pod:
  select(.kind | IN("DaemonSet", "Deployment", "ReplicaSet", "ReplicationController", "StatefulSet"))
  | pod_spec;

def workload_pod:
  service_pod, (select(.kind | IN("Job", "CronJob")) | pod_spec);
