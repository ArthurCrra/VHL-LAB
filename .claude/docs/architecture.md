# Arquitetura — lab-vhl

## Visão geral

Uma VM (VirtualBox, Ubuntu 24.04) hospeda um cluster **k3s single-node**. Todo o
provisionamento é feito por Ansible rodando **dentro** da VM (`ansible_local`).
O host acessa a aplicação pelo IP da rede privada da VM (`192.168.56.20`) via
Ingress.

## Camadas

| Camada | Tecnologia | Papel |
|--------|-----------|-------|
| Infra/VM | Vagrant + VirtualBox | Cria a VM e a rede host-only |
| Config | Ansible (roles) | Instala e configura tudo na VM |
| Orquestração | k3s | Kubernetes single-node (Traefik/Ingress embutido) |
| Plataforma | cert-manager, kube-prometheus-stack | TLS e observabilidade |
| Aplicação | WordPress + MySQL | Carga de trabalho do lab |

## Fluxo de provisionamento

```
vagrant up
  └─ ansible_local → ansible-playbook (dentro da VM)
       ├─ role common   : pacotes base, limites de inotify
       ├─ role k3s       : instala k3s + Helm, configura kubeconfig
       ├─ role platform  : helm install cert-manager + kube-prometheus-stack
       └─ role app       : kubectl apply na ordem:
                              1. tls/         (ClusterIssuer + CA)
                              2. app/         (WordPress + MySQL + Ingress)
                              3. observability/ (PrometheusRule)
```

## Fluxo de request (runtime)

```
host → https://wordpress.vhl.lab (192.168.56.20:443)
     → Traefik (Ingress, TLS termination via cert wordpress-tls)
     → Service wordpress:80 → Pod WordPress
     → Service mysql:3306 → Pod MySQL (PVC local-path)
```

## Namespaces

- `app` — WordPress, MySQL, Ingress
- `cert-manager` — cert-manager + CA do lab
- `monitoring` — Prometheus, Grafana, Alertmanager, exporters, PrometheusRule
- `kube-system` — Traefik, CoreDNS, local-path-provisioner (default do k3s)

## Decisões-chave

Resumidas aqui; justificativa completa no `README.md` (seção *Decisões
técnicas*): k3s direto na VM (não k3d), `ansible_local` (não Ansible no host),
manifests kustomize (não chart Bitnami), TLS com CA self-signed.
