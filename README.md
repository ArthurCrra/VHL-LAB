# lab-vhl — Ambiente Kubernetes local (Teste Técnico DevOps Jr · VHL Sistemas)

## Resumo

Montei um ambiente local reproduzível que sobe, a partir de um único `vagrant up`,
uma VM com um **cluster Kubernetes (k3s)** rodando uma aplicação
**WordPress + MySQL** containerizada, acessível da minha máquina via **Ingress com
HTTPS**, com **observabilidade** (Prometheus + Grafana + regra de alerta) e um
**pipeline de CI**. Validei de ponta a ponta: o provisionamento (Ansible) termina
com `failed=0`, os pods de WordPress e MySQL ficam `1/1` e o acesso
`https://wordpress.vhl.lab` funciona a partir do host com o certificado emitido
pela minha CA (`lab-vhl-ca`).

---

### Estrutura do repositório

```
.
├── Vagrantfile               # 1 VM Ubuntu 24.04 (VirtualBox) + provisioner ansible_local
├── Makefile                  # interface: make up / provision / kubeconfig / app-url ...
├── ansible/
│   ├── playbook.yml          # orquestra as roles
│   ├── inventory/hosts.yml    # conexão local (roda dentro da VM)
│   └── roles/
│       ├── common/           # pacotes base + limites de inotify
│       ├── k3s/              # instala k3s single-node + Helm
│       ├── platform/         # cert-manager + kube-prometheus-stack (Helm)
│       └── app/              # aplica os manifests na ordem certa
├── k8s/
│   ├── app/                  # WordPress + MySQL + Ingress (kustomize)
│   ├── tls/                  # ClusterIssuer + CA self-signed
│   └── observability/        # PrometheusRule (alerta)
├── .github/workflows/ci.yml  # CI: yamllint, ansible-lint, kustomize+kubeconform
└── .claude/                  # config do Claude Code (agents, skills, docs)
```

---

## Passo a passo

### Pré-requisitos (no host)

- **Vagrant** ≥ 2.4
- **VirtualBox** ≥ 7.0
- ~4 GB de RAM livres e ~10 GB de disco

Não precisa instalar Ansible, kubectl ou Helm no host: o Ansible é instalado
**dentro da VM** pelo provisioner `ansible_local`, e o `kubectl`/`helm` vivem no
cluster. O host só precisa de Vagrant + VirtualBox.

### 1. Subir o ambiente

```bash
git clone <url-deste-repo> lab-vhl
cd lab-vhl
make up        # = vagrant up  (sobe a VM e roda todo o provisionamento)
```

### 2. Configurar o acesso externo (host)

Adicionei os hostnames ao `/etc/hosts` apontando para o IP da VM:

```
echo "192.168.56.20  wordpress.vhl.lab grafana.vhl.lab" | sudo tee -a /etc/hosts
```

### 3. Acessar a aplicação

- **WordPress:** https://wordpress.vhl.lab
  o navegador mostra aviso de certificado, porque a CA é self-signed
- **Grafana:** https://grafana.vhl.lab — usuário `admin`, senha `admin-lab-vhl`
  ou `make grafana-password`


### Comandos úteis (`make help`)

```
make up                 Sobe a VM e provisiona tudo
make provision          Re-roda o playbook inteiro (VM já de pé)
make provision-app      Re-aplica só a aplicação/manifests
make kubeconfig         Exporta o kubeconfig para o host
make grafana-password   Mostra a senha do Grafana
make app-url            Mostra as URLs e a linha do /etc/hosts
make ssh                SSH na VM
make destroy            Destrói a VM
```

### Comprovação das métricas e do alerta

```bash
make ssh
# Targets sendo coletados:
kubectl -n monitoring get servicemonitors
# Regra de alerta carregada no Prometheus:
kubectl -n monitoring get prometheusrule lab-vhl-app-rules
```

A aba **Status → Targets** mostra os alvos coletados e **Alerts** mostra as
regras `WordPressDown` e `MySQLDown`. Para ver um alerta disparar:

```bash
kubectl -n app scale deploy/wordpress --replicas=0   # após ~2min: WordPressDown firing
kubectl -n app scale deploy/wordpress --replicas=1   # volta ao normal
```

---

## Decisões técnicas

### Por que k3s direto na VM (e não k3d ou kubeadm)
O enunciado pede o cluster rodando **"nas VMs provisionadas"**. Escolhi o **k3s**
porque ele instala o Kubernetes diretamente no SO da VM — a VM **é** o nó.
Cheguei a considerar o **k3d** (que roda k3s dentro de containers Docker), que é
ótimo para simular multi-nó numa VM só e traz registry embutido, mas ali o
cluster roda *no Docker dentro da VM*, adicionando uma camada de aninhamento que
foge da redação do desafio. Com o k3s ganhei um Kubernetes
completo e leve, já com **Traefik (Ingress)** embutido.

### Por que Ansible via `ansible_local` (e não o provisioner de host)
Quis que "clonar e `vagrant up`" funcionasse sem instalar nada além de Vagrant +
VirtualBox. Por isso o Ansible é instalado e executado **dentro da VM**, em vez de
rodar do host. As roles usam só módulos do `ansible.builtin` + `command`/`shell`
para `kubectl` e `helm`, evitando depender de collections externas
(`kubernetes.core`, `ansible.posix`).

### Por que manifests Kubernetes "na mão" (kustomize) em vez do chart Bitnami
Poderia ter usado o chart `bitnami/wordpress`, mas preferi escrever os manifests
via **kustomize** por ficar mais transparente para avaliação —
mostra Deployment, Service, PVC, Secret e Ingress de forma explícita.
Usei as imagens oficiais do Docker Hub (`wordpress`, `mysql`).

### Acesso externo via Ingress (Traefik) + rede host-only
A VM tem uma interface `private_network` com IP fixo `192.168.56.20`. O Traefik
(Ingress padrão do k3s) escuta nas portas 80/443 do nó, então o host alcança a
aplicação direto pelo IP — sem `port-forward` nem camada extra. Também coloquei o
IP privado no `--tls-san` do k3s, para o kubeconfig exportado funcionar a partir
do host.

### TLS com cert-manager + CA self-signed
Como é um domínio local (`*.vhl.lab`), não tem como usar Let's Encrypt. Montei uma
cadeia self-signed no cert-manager: um issuer bootstrap emite uma **CA própria do
lab**, e um **CA issuer** assina os certificados das aplicações via annotation no
Ingress (`cert-manager.io/cluster-issuer`). Assim os certificados têm uma raiz
consistente (dá para confiar nela importando a CA no host).

### Observabilidade com kube-prometheus-stack
Um único chart entrega Prometheus, Grafana, Alertmanager, node-exporter e
kube-state-metrics já integrados. A regra de alerta (`PrometheusRule`) usa
métricas do kube-state-metrics (`kube_deployment_status_replicas_available`) para
detectar WordPress/MySQL indisponíveis — não envia notificação (não configurei
receiver), como o enunciado permite.

### CI
O pipeline (GitHub Actions) roda em 3 frentes: `yamllint` (estilo YAML),
`ansible-lint` (boas práticas Ansible) e `kustomize build` + `kubeconform`
(validação de schema dos manifests). Como não há build de imagem própria (a app é
pronta), o CI foca em **validar a infraestrutura como código**.

---

## Troubleshooting

### Problemas que enfrentei ao subir o ambiente

Esses dois quebraram o meu `make up` e resolvi depurando pelos logs.

#### 1. O `/vagrant` não montava → o Ansible não achava o playbook
Ao rodar `make up`, o provisionamento abortava com:
```
==> vhl-cluster: Running provisioner: ansible_local...
`playbook` does not exist on the guest: /vagrant/ansible/playbook.yml
```
Entrei na VM e vi que o `/vagrant` nem existia (`ls: cannot access '/vagrant'`) —
ou seja, o synced folder não tinha montado, e sem ele o `ansible_local` não enxerga o repositório.

Investigando, descobri que o plugin **`vagrant-vbguest`** (instalado no meu host)
detectava divergência das VirtualBox Guest Additions (host 7.2.6 × guest 7.2.4) e
tentava **recompilá-las** a cada boot. A recompilação precisa do pacote
`linux-headers-$(uname -r)`, que **não existia no apt** daquela box:
```
E: Package 'linux-headers-6.8.0-86-generic' has no installation candidate
```
A recompilação falhava e abortava o boot **antes** de montar o `/vagrant`.
Confirmei que as Guest Additions que já vêm na box funcionam montando o
`/vagrant` na mão (`sudo mount -t vboxsf vagrant /vagrant` deu certo).

**Como resolvi:** desliguei a auto-atualização do vbguest no `Vagrantfile`, com um
guard para não exigir o plugin de quem clona o repo:
```ruby
if Vagrant.has_plugin?("vagrant-vbguest")
  config.vbguest.auto_update = false
end
```
Depois disso, o `vagrant reload --provision` montou o `/vagrant` e o Ansible rodou
o playbook normalmente.

#### 2. MySQL em `CrashLoopBackOff` → WordPress respondendo HTTP 500
Na sequência, o provisionamento falhou esperando o MySQL:
```
kubectl -n app rollout status deploy/mysql --timeout=180s
→ error: timed out waiting for the condition
```
O pod do MySQL reiniciava em loop e o WordPress ficava `0/1`, com os probes
falhando em 500. Fui nos logs do MySQL (`kubectl -n app logs deploy/mysql --previous`):
```
[ERROR] [MY-000067] [Server] unknown variable 'default-authentication-plugin=caching_sha2_password'.
[ERROR] [MY-010119] [Server] Aborting
```
Eu tinha passado `--default-authentication-plugin=caching_sha2_password` nos
`args` do MySQL. Essa opção foi **removida no MySQL 8.4** (estava
deprecada desde o 8.0): o `mysqld` não a reconhece e aborta no boot. O HTTP 500 do
WordPress era só o sintoma secundário de ele não conseguir falar com o banco.

**Como resolvi:** removi a flag (no 8.4 o `caching_sha2_password` **já é o padrão**)
e recriei o PVC para o datadir inicializar do zero. Depois disso os dois pods
sobem `1/1` e o WordPress passa a redirecionar para `/wp-admin/install.php` —
sinal de que conecta no MySQL.

### Outros pontos de atenção que já tratei no design

Coisas que eu sabia que dariam problema e por isso já deixei resolvidas:

- **Ansible sem dependência no host:** usei o `ansible_local` justamente para o
  host não precisar ter Ansible — só Vagrant + VirtualBox.
- **kubeconfig acessível do host:** instalei o k3s com `--tls-san 192.168.56.20`
  (senão o certificado da API não cobriria o IP da VM) e o `make kubeconfig`
  reescreve `127.0.0.1` para o IP da VM.
- **WordPress atrás de TLS:** como o Traefik termina o TLS e encaminha HTTP ao
  pod, sem tratamento o WordPress entraria em loop de redirect. Adicionei o
  `WORDPRESS_CONFIG_EXTRA` para ele confiar no header `X-Forwarded-Proto`.
- **inotify:** a role `common` eleva `fs.inotify.max_user_instances/watches`,
  senão o Prometheus/Grafana estouram com "too many open files".
- **Descoberta da regra de alerta:** configurei `ruleSelectorNilUsesHelmValues:
  false` nos values, para o Prometheus carregar minha PrometheusRule.
