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
    mkdir -p -- var dogs compose
    cp -- k8s/compose.kustomization.yaml compose/kustomization.yaml
    ln -s ${tools} var/nix
    export DOG_TOKEN=fixture
    echo 'name: rover' > dogs/config.sec.yml
    cat > dogs/docker-compose.yml <<'EOF'
    services:
      rover:
        image: example/rover
        labels:
          kompose.init.containers.image: example/rover
          kompose.init.containers.command: '["echo", "rover"]'
          kompose.volume.storage-class-name: mnt
        environment:
          DOG_TOKEN:
        ports: [8080]
        volumes:
          - shared:/shared
          - ./config.sec.yml:/etc/config.yml:ro
      spot:
        image: example/spot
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
          kompose.volume.storage-class-name: mnt
        volumes:
          - shared:/shared
          - data:/data
      lassie:
        image: example/lassie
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
    bash k8s/libexec/compose.sh "$PWD/dogs" "$PWD/compose" |
      gojq --yaml-input --slurp -e '
        def secrets: .[] | select(.kind == "Secret");
        (secrets | select(.stringData.DOG_TOKEN == "fixture").metadata.name) as $token |
        (secrets | select(.stringData["config.sec.yml"] == "name: rover\n").metadata.name) as $file |
        [.[] | (.spec.template // .spec.jobTemplate.spec.template).spec.containers[]?] as $containers |
        ([.[] | select(.kind == "PersistentVolumeClaim") | .metadata.name] == ["shared"]) and
        any(.[]; .kind == "PersistentVolumeClaim" and .spec.storageClassName == "mnt") and
        any(.[]; .kind == "Deployment" and .metadata.name == "rover" and
          .spec.template.spec.hostUsers == false and
          any(.spec.template.spec.volumes[]; .persistentVolumeClaim.claimName == "shared") and
          any(.spec.template.spec.volumes[]; .secret.secretName == $file) and
          any(.spec.template.spec.containers[].env[]; .valueFrom.secretKeyRef == {name:$token, key:"DOG_TOKEN"})) and
        any(.[]; .kind == "StatefulSet" and
          .spec.template.spec.hostUsers == false and
          ([.spec.volumeClaimTemplates[] | .metadata.name] | sort) == ["data", "shared"] and
          all(.spec.volumeClaimTemplates[]; .spec.storageClassName == "mnt") and
          all(.spec.template.spec.volumes[]?; .persistentVolumeClaim == null)) and
        ($containers | length == 5) and
        all($containers[]; .securityContext.allowPrivilegeEscalation == false) and
        all(.[] | (.spec.template // .spec.jobTemplate.spec.template).spec | (.containers[]?, .initContainers[]?);
          .imagePullPolicy == "Always" and
          (.securityContext | .runAsUser == null and .runAsGroup == null and .runAsNonRoot == null)) and
        any(.[]; .kind == "CronJob" and .spec.jobTemplate.spec.template.spec.hostUsers == false) and
        any(.[]; .metadata.name == "fido" and .spec.template.spec.hostUsers == false) and
        any(.[] | .spec.template.spec.initContainers[]?; .image == "example/rover" and
          any(.env[]; .valueFrom.secretKeyRef == {name:$token, key:"DOG_TOKEN"})) and
        any(.[] | .spec.template.spec.initContainers[]?; .image == "example/helper" and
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
