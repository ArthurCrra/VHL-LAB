Vagrant.configure("2") do |config|
  config.vm.box         = "bento/ubuntu-24.04"
  config.vm.box_version = "202510.26.0"

  # vbguest recompilaria as Guest Additions a cada boot e falharia; as da box bastam.
  if Vagrant.has_plugin?("vagrant-vbguest")
    config.vbguest.auto_update = false
  end

  config.vm.define "vhl-cluster" do |node|
    node.vm.hostname = "vhl-cluster"
    node.vm.network "private_network", ip: "192.168.56.20"

    node.vm.provider "virtualbox" do |vb|
      vb.name   = "vhl-cluster"
      vb.memory = ENV.fetch("LAB_VM_MEMORY", "4096").to_i
      vb.cpus   = ENV.fetch("LAB_VM_CPUS", "2").to_i
    end

    # Ansible roda dentro da VM (host só precisa de Vagrant + VirtualBox).
    node.vm.provision "ansible_local" do |ansible|
      ansible.playbook       = "ansible/playbook.yml"
      ansible.inventory_path = "ansible/inventory/hosts.yml"
      ansible.limit          = "all"
      ansible.compatibility_mode = "2.0"
    end
  end
end
