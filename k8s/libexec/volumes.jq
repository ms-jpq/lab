include "utils";

def stateful_claims:
  def statefulsets: .[] | select(.kind == "StatefulSet");
  def template_names: .spec.volumeClaimTemplates[]?.metadata.name;
  def volumes: (pod_spec // .spec) | .volumes[]?;
  def claim: .persistentVolumeClaim.claimName;

  del(statefulsets | template_names as $name | volumes | select(.name == $name and claim == $name))
  | [statefulsets | template_names] as $templates
  | [.[] | volumes | claim | strings] as $mounted
  | ($templates - $mounted) as $redundant
  | del(.[] | select(.kind == "PersistentVolumeClaim" and (.metadata.name | IN($redundant[]))));
