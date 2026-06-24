---
description: Cria uma nova role Ansible no lab-vhl seguindo as convenções do projeto
user_invocable: true
---

# Criar nova role Ansible

Cria uma role nova em `ansible/roles/` consistente com as existentes
(`common`, `k3s`, `platform`, `app`).

## Informações necessárias

Pergunte o que não veio nos argumentos:

1. **Nome** da role (kebab-case, ex: `redis`, `node-exporter`)
2. **Descrição** — o que provisiona
3. **Tasks** — o que deve fazer
4. **Variáveis** configuráveis (com defaults) — versões devem ser **pinadas**
5. Precisa de **handlers**? **files/templates**?
6. **Posição no playbook** (após qual role) e **tag**

## Convenções do projeto (siga à risca)

- Use **apenas `ansible.builtin`** + `command`/`shell`. NÃO use collections
  externas (`kubernetes.core`, `ansible.posix`). Para falar com o cluster,
  shelle `kubectl`/`helm` com `environment: { KUBECONFIG: "{{ kubeconfig_path }}" }`.
- Todo `command`/`shell` precisa de `changed_when` (ou `creates`) para
  idempotência e para passar no `ansible-lint`.
- Versões (charts, binários, imagens) ficam em `defaults/main.yml`, pinadas.
- Comente o **porquê** das decisões não óbvias.

## Passos

1. Leia 1-2 roles existentes para espelhar o estilo.
2. Crie `ansible/roles/<nome>/{tasks,defaults}/main.yml` (e `handlers/`,
   `files/` se necessário).
3. Registre a role em `ansible/playbook.yml` com uma `tag` própria.
4. Adicione um target `provision-<nome>` no `Makefile`.
5. Atualize `.claude/CLAUDE.md` e `.claude/docs/architecture.md` se a role muda
   a arquitetura.
6. Rode `ansible-lint ansible/` para validar.
7. Dispare o agent `security-audit` se a role mexer em rede/segredos/containers.
