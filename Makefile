.PHONY: help up down destroy ssh status provision provision-common provision-k3s provision-platform provision-app kubeconfig grafana-password app-url

VM = vhl-cluster
ANSIBLE_IN_VM = vagrant ssh $(VM) -c "cd /vagrant/ansible && sudo ansible-playbook playbook.yml

help: ## Mostra esta ajuda
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-22s\033[0m %s\n", $$1, $$2}'

# ─── Vagrant ───────────────────────────────────────────────

up: ## Sobe a VM e provisiona tudo (vagrant up)
	vagrant up

down: ## Desliga a VM
	vagrant halt

destroy: ## Destrói a VM por completo
	vagrant destroy -f

ssh: ## Acessa a VM via SSH
	vagrant ssh $(VM)

status: ## Status da VM
	vagrant status

# ─── Provisionamento (Ansible avulso, VM já de pé) ─────────

provision: ## Roda o playbook inteiro (dentro da VM)
	$(ANSIBLE_IN_VM)"

provision-common: ## Apenas pacotes base e ajustes de SO
	$(ANSIBLE_IN_VM) --tags common"

provision-k3s: ## Apenas instalação do k3s
	$(ANSIBLE_IN_VM) --tags k3s"

provision-platform: ## Apenas plataforma (cert-manager + observabilidade)
	$(ANSIBLE_IN_VM) --tags platform"

provision-app: ## Apenas a aplicação (WordPress + MySQL + TLS)
	$(ANSIBLE_IN_VM) --tags app"

# ─── Utilitários ───────────────────────────────────────────

kubeconfig: ## Exporta o kubeconfig da VM para ./kubeconfig (host)
	@vagrant ssh $(VM) -c "sudo cat /etc/rancher/k3s/k3s.yaml" 2>/dev/null \
		| sed 's/127.0.0.1/192.168.56.20/' > kubeconfig
	@echo "kubeconfig salvo em ./kubeconfig"
	@echo "use: export KUBECONFIG=\$$PWD/kubeconfig && kubectl get nodes"

grafana-password: ## Mostra a senha admin do Grafana
	@vagrant ssh $(VM) -c "sudo kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d && echo"

app-url: ## Mostra as URLs de acesso à aplicação
	@echo "WordPress : https://wordpress.vhl.lab  (adicione '192.168.56.20 wordpress.vhl.lab grafana.vhl.lab' ao /etc/hosts)"
	@echo "Grafana   : https://grafana.vhl.lab"
