# Runbook — lab-vhl

Operação do dia a dia, diagnóstico e tarefas comuns.

## Subir / derrubar

```bash
make up         # sobe a VM e provisiona tudo
make down       # desliga (preserva estado)
make destroy    # apaga a VM
make provision  # re-roda o playbook (VM de pé) — idempotente
```

Re-rodar parte do provisionamento:

```bash
make provision-k3s        # só k3s
make provision-platform   # só cert-manager + observabilidade
make provision-app        # só app + tls + network + alerta
```

## Acesso

```bash
# /etc/hosts do host:
192.168.56.20  wordpress.vhl.lab grafana.vhl.lab

make kubeconfig                      # exporta ./kubeconfig p/ o host
export KUBECONFIG=$PWD/kubeconfig
kubectl get nodes
make ssh                             # entra na VM (kubectl já configurado lá)
make grafana-password                # senha do Grafana
```

## Diagnóstico

```bash
kubectl get pods -A                            # visão geral
kubectl -n app get pods,svc,ingress,pvc        # aplicação
kubectl -n app describe ingress wordpress      # estado do Ingress/TLS
kubectl -n app logs deploy/wordpress           # logs da app
kubectl -n app logs deploy/mysql               # logs do banco

# TLS / cert-manager
kubectl -n app get certificate                 # READY=True?
kubectl get clusterissuer
kubectl -n cert-manager get pods

# Observabilidade
kubectl -n monitoring get prometheusrule lab-vhl-app-rules
kubectl -n monitoring get pods
```

## Verificar a regra de alerta disparando

```bash
kubectl -n app scale deploy/wordpress --replicas=0   # após ~2min: WordPressDown
# Prometheus UI:
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090
#   → http://localhost:9090/alerts
kubectl -n app scale deploy/wordpress --replicas=1   # normaliza
```

## Problemas comuns

| Sintoma | Causa provável | Ação |
|---------|----------------|------|
| Cert do WordPress não fica READY | cert-manager ainda subindo / ClusterIssuer não aplicado | `kubectl -n cert-manager get pods`; reaplicar `make provision-app` |
| 404/502 no Ingress | WordPress ainda não pronto | `kubectl -n app rollout status deploy/wordpress` |
| `kubectl` do host dá erro TLS | kubeconfig com `127.0.0.1` | usar `make kubeconfig` (reescreve p/ o IP) |
| WordPress em loop de redirect | header X-Forwarded-Proto | conferir `WORDPRESS_CONFIG_EXTRA` no deployment |
| PrometheusRule não aparece | selector por label | values com `ruleSelectorNilUsesHelmValues: false` |
| Pods "too many open files" | limites de inotify | `make provision-common` (ajusta sysctl) |

Mais detalhes no `README.md` (seção *Troubleshooting*).
