{ pkgs, run, ... }:
let
  tools = pkgs.buildEnv {
    name = "compose-tools";
    paths = with pkgs; [
      gettext
      gojq
      kompose
      kustomize
      libossp_uuid
    ];
  };
in
run "compose-readiness"
  [ tools ]
  [
    ../../k8s
  ]
  ''
    cd "$TMPDIR"
    ln -s "$src/k8s" k8s
    mkdir -p var dogs
    ln -s ${tools} var/nix
    export DOG_TOKEN=fixture
    echo 'name: rover' > dogs/config.sec.yml
    cat > dogs/docker-compose.yml <<'EOF'
    services:
      rover:
        image: example/rover
        user: "0"
        labels:
          kompose.init.containers.image: example/rover
          kompose.volume.storage-class-name: nfs-soft
        environment:
          DOG_TOKEN:
        ports: [8080]
        volumes:
          - shared:/shared
          - ./config.sec.yml:/etc/config.yml:ro
      spot:
        image: example/spot
        user: "1001:1002"
        ports: [8000]
        healthcheck:
          start_period: 90s
          interval: 10s
          retries: 6
        labels:
          kompose.controller.type: statefulset
          kompose.service.healthcheck.liveness.tcp_port: 8000
          kompose.service.healthcheck.readiness.http_get_path: /ready
          kompose.service.healthcheck.readiness.http_get_port: 9000
          kompose.volume.storage-class-name: nfs-hard
        volumes:
          - shared:/shared
          - data:/data
      lassie:
        image: example/lassie
        user: "0"
        environment:
          DOG_TOKEN:
        labels:
          kompose.init.containers.image: example/helper
        ports: ["5353/udp"]
      fido:
        image: example/fido
        ports: [8081, 8082]
      buck:
        image: example/buck
        restart: on-failure
        ports: [9999]
        labels:
          kompose.cronjob.schedule: "@hourly"
    volumes:
      shared:
      data:
    EOF
    bash k8s/libexec/compose.sh render "$PWD/dogs" komposed-dogs |
      gojq --yaml-input --slurp -e '
        def secrets: .[] | select(.kind == "Secret");
        (secrets | select(.stringData.DOG_TOKEN == "fixture").metadata.name) as $token |
        (secrets | select(.stringData["config.sec.yml"] == "name: rover\n").metadata.name) as $file |
        [.[] | (.spec.template // .spec.jobTemplate.spec.template).spec.containers[]?] as $containers |
        ([.[] | select(.kind == "PersistentVolumeClaim") | .metadata.name] == ["shared"]) and
        any(.[]; .kind == "PersistentVolumeClaim" and .spec.storageClassName == "nfs-soft") and
        any(.[]; .kind == "Deployment" and .metadata.name == "rover" and
          .spec.template.spec.hostUsers == true and
          any(.spec.template.spec.volumes[]; .persistentVolumeClaim.claimName == "shared") and
          any(.spec.template.spec.volumes[]; .secret.secretName == $file) and
          any(.spec.template.spec.containers[].env[]; .valueFrom.secretKeyRef == {name:$token, key:"DOG_TOKEN"})) and
        any(.[]; .kind == "StatefulSet" and
          .spec.template.spec.hostUsers == true and
          ([.spec.volumeClaimTemplates[] | .metadata.name] | sort) == ["data", "shared"] and
          all(.spec.volumeClaimTemplates[]; .spec.storageClassName == "nfs-hard") and
          all(.spec.template.spec.volumes[]?; .persistentVolumeClaim == null)) and
        ($containers | length == 5) and
        all($containers[]; .securityContext.allowPrivilegeEscalation == false) and
        any($containers[]; .name == "spot" and .securityContext.runAsUser == 1001 and
          .securityContext.runAsGroup == 1002 and .securityContext.runAsNonRoot) and
        any(.[]; .kind == "CronJob" and .spec.jobTemplate.spec.template.spec.hostUsers == false) and
        any(.[]; .metadata.name == "fido" and .spec.template.spec.hostUsers == false) and
        any($containers[]; .name == "fido" and .securityContext.runAsNonRoot == null) and
        any($containers[]; .name == "lassie" and .securityContext.runAsUser == 0 and .securityContext.runAsNonRoot == null) and
        any(.[] | .spec.template.spec.initContainers[]?; .image == "example/rover" and
          .securityContext.runAsUser == 0 and .securityContext.runAsNonRoot == false and
          any(.env[]; .valueFrom.secretKeyRef == {name:$token, key:"DOG_TOKEN"})) and
        any(.[] | .spec.template.spec.initContainers[]?; .image == "example/helper" and
          .securityContext.runAsUser == null and .securityContext.runAsNonRoot == null and
          any(.env[]; .valueFrom.secretKeyRef == {name:$token, key:"DOG_TOKEN"})) and
        ($containers | map(select(.livenessProbe != null) | [.name, .livenessProbe])) == [
          ["spot", {tcpSocket: {port: 8000}, initialDelaySeconds: 90, periodSeconds: 10, failureThreshold: 6}]
        ] and
        ($containers | map({key: .name, value: .readinessProbe}) | from_entries) == {
          rover: {tcpSocket: {port: 8080}},
          spot: {httpGet: {path: "/ready", port: 9000}},
          lassie: null, fido: null, buck: null
        }
      '
  ''
