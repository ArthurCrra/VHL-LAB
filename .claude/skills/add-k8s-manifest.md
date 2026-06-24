---
description: Adiciona um novo recurso/manifesto Kubernetes ao lab-vhl no padrão do projeto
user_invocable: true
---

# Adicionar manifesto Kubernetes

Cria um novo manifesto (ou conjunto) em `k8s/` e garante que ele seja aplicado
pelo provisionamento.

## Informações necessárias

Pergunte o que não veio nos argumentos:

1. **O que** é o recurso (app nova, componente, política, etc.)
2. **Namespace** alvo
3. **Categoria** — em qual subpasta entra: `app/`, `tls/`,
   `observability/` (ou uma nova)
4. Precisa de **Ingress/TLS**? **PVC**?

## Convenções do projeto

- Imagens **pinadas** por tag (origem oficial sempre que possível).
- App nova: inclua Deployment, Service, e (se exposta) Ingress com
  `cert-manager.io/cluster-issuer: selfsigned-issuer` e bloco `tls`.
- Defina `resources.requests/limits` (VM single-node ~4GB).
- Se o conjunto for em `app/`, adicione o arquivo ao `k8s/app/kustomization.yaml`.

## Passos

1. Leia os manifests vizinhos para espelhar o estilo.
2. Crie o(s) arquivo(s) YAML na subpasta correta.
3. Se aplicável, registre no `kustomization.yaml` ou na role `app`
   (`ansible/roles/app/tasks/main.yml`) respeitando a ordem de dependência
   (tls → app → network → observability).
4. Valide localmente:
   `kustomize build k8s/app | kubeconform -strict -ignore-missing-schemas -summary`
5. Dispare o agent `security-audit` (rede/segredos/exposição).
