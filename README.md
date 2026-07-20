# phpMyAdmin + MySQL sur Kubernetes

Projet ESGI, cours VXLAN & Kubernetes. Cluster `kind` 3 nœuds (provider **podman**), namespace `database`.

## Créer le cluster

```bash
$env:KIND_EXPERIMENTAL_PROVIDER = "podman"
kind create cluster --config kind-cluster.yaml --name esgi
```

## Déployer

```bash
cp manifests/01-secret.yaml.example manifests/01-secret.yaml   # puis éditer MYSQL_ROOT_PASSWORD (fichier gitignoré, jamais commité)
kubectl apply -f manifests/
kubectl apply -f manifests/bonus/pdb.yaml

kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.0/standard-install.yaml
helm install --create-namespace --namespace kgateway-system kgateway oci://cr.kgateway.dev/kgateway-dev/charts/kgateway
openssl req -x509 -newkey rsa:2048 -nodes -keyout tls.key -out tls.crt -days 365 -subj "/CN=pma.local" -addext "subjectAltName=DNS:pma.local"
kubectl -n database create secret tls pma-tls --cert=tls.crt --key=tls.key
kubectl apply -f manifests/bonus/gateway-egress-to-pma.yaml -f manifests/bonus/gateway-ingress-from-anywhere.yaml -f manifests/bonus/gateway.yaml -f manifests/bonus/httproute.yaml
kubectl -n database patch svc http-gateway --type merge -p '{"spec":{"type":"NodePort","ports":[{"name":"listener-80","port":80,"targetPort":80,"nodePort":30880,"protocol":"TCP"},{"name":"listener-443","port":443,"targetPort":443,"nodePort":30843,"protocol":"TCP"}]}}'

kubectl apply -f https://raw.githubusercontent.com/kite-org/kite/main/deploy/install.yaml
kubectl -n kube-system patch svc kite --type merge -p '{"spec":{"type":"NodePort","ports":[{"port":8080,"targetPort":8080,"nodePort":30900,"protocol":"TCP"}]}}'
kubectl -n database get pods -w
```

Ajouter `127.0.0.1 pma.local` dans le hosts avant de tester http(s)://pma.local.

## Tester

1. http://localhost:8080, login `host=mysql`, `user=root`, `pass=ChangeMe123!` (`manifests/01-secret.yaml`)
2. Créer une DB de test, y insérer des données
3. `kubectl -n database delete pod -l app=mysql` : le Pod redémarre, les données sont toujours là
4. NetworkPolicies : un Pod tiers résout `mysql` en DNS mais `nc mysql 3306` échoue (`punt!`). phpMyAdmin, lui, se connecte normalement
5. Kite : http://localhost:9090 (NodePort fixe, pas de port-forward. Port 9000 pris par un autre service local, d'où 9090)
6. Gateway : http://pma.local et https://pma.local (`-k` pour ignorer le warning cert, self-signed)
7. PDB : `kubectl drain esgi-worker2 --ignore-daemonsets --delete-emptydir-data` doit être refusé (`minAvailable: 1`), puis `kubectl uncordon esgi-worker2`

## Rapport

**1. phpMyAdmin connecté à MySQL**

Login réussi (`host=mysql`, `user=root`, résolution DNS interne), DB de test `tp_test` créée et visible.
Persistance validée : `kubectl -n database delete pod -l app=mysql`, le pod est recréé, les données sont toujours là (PVC).

![phpMyAdmin connecté](screenshots/01-pma-connected.png)

**2. NetworkPolicies, isolation réseau**

Un Pod tiers dans le namespace résout `mysql` en DNS (la policy `allow-internal-dns` est ouverte à tout le
namespace, c'est voulu) mais `nc mysql 3306` échoue (`punt!`). Seule la policy `mysql-ingress-from-pma`
autorise l'accès, réservé à phpMyAdmin. Le `deny-all` isole tout le reste par défaut.

![NetworkPolicy bloque un pod tiers](screenshots/02-networkpolicy-blocked.png)

**3. Kite, supervision du cluster**

Cluster importé en mode `in-cluster`, Pods `mysql-*` et `phpmyadmin-*` visibles et `Running`.

![Kite montrant les pods](screenshots/03-kite.png)
