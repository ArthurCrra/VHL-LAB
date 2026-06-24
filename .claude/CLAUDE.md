# lab-vhl — Cluster Kubernetes local (Vagrant + Ansible + k3s)

Ambiente de lab que sobe, via `vagrant up`, uma VM com k3s rodando WordPress +
MySQL, exposto por Ingress HTTPS, com observabilidade e CI.
Feito como teste técnico DevOps Jr (VHL Sistemas).

## Stack

- **VM**: Vagrant + VirtualBox, Ubuntu 24.04 (1 nó)
- **Provisionamento**: Ansible via `ansible_local` (roda dentro da VM)
- **Kubernetes**: k3s single-node (Traefik/Ingress embutido)
- **App**: WordPress + MySQL 8.4 (manifests kustomize, imagens oficiais)
- **TLS**: cert-manager + CA self-signed
- **Observabilidade**: kube-prometheus-stack (Prometheus + Grafana + Alertmanager)
- **CI**: GitHub Actions (yamllint, ansible-lint, kustomize + kubeconform)

## Estrutura

```
Vagrantfile            # 1 VM + provisioner ansible_local
ansible/               # playbook + roles: common, k3s, platform, app
k8s/                   # manifests: app/ tls/ observability/
.github/workflows/     # CI
.claude/               # agents, skills, docs (este diretório)
```

## Como rodar

```bash
make up            # sobe VM + provisiona tudo
make provision     # re-roda o playbook (VM de pé)
make kubeconfig    # exporta kubeconfig p/ o host
make help          # lista os comandos
```

Acesso: adicionar `192.168.56.20 wordpress.vhl.lab grafana.vhl.lab` ao
`/etc/hosts`. WordPress: https://wordpress.vhl.lab · Grafana: http://grafana.vhl.lab
(admin / admin-lab-vhl).

## Convenções

- Roles usam só `ansible.builtin` + `command`/`shell` (kubectl/helm). Sem
  collections externas, para maximizar reprodutibilidade.
- Manifests Kubernetes ficam em `k8s/` (versionados), aplicados pela role `app`
  na ordem: tls → app → observability.
- Versões de k3s/helm/charts são **pinadas** nos `defaults/main.yml` das roles.

## Proatividade — agents

Ao modificar **roles Ansible, manifests Kubernetes, Dockerfiles ou o
Vagrantfile**, rode o agent `security-audit` (`.claude/agents/security-audit.md`).
Ao revisar mudanças de infra em geral, use `infra-review`. Os agents NÃO fazem
parte do ambiente — são sub-agents do Claude Code.

## Documentação

- `.claude/docs/architecture.md` — visão de arquitetura e fluxo
- `.claude/docs/runbook.md` — operação, troubleshooting e tarefas comuns
- `README.md` (raiz) — entregável completo do desafio (Resumo, Passo a passo,
  Decisões técnicas, Troubleshooting)
