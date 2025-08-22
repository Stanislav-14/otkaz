#считываем данные об образе ОС
data "yandex_compute_image" "ubuntu_2204_lts" {
  family = "ubuntu-2204-lts"
}

resource "yandex_vpc_network" "network1" {
  name        = "network1"
}

resource "yandex_vpc_subnet" "subnet1" {
  name           = "subnet1"
  v4_cidr_blocks = ["172.24.8.0/24"]
  network_id     = yandex_vpc_network.network1.id
  zone           = "ru-central1-a"
}

resource "yandex_lb_target_group" "group1" {
  name = "group1"

  dynamic "target" {
    for_each = yandex_compute_instance.my-vm
    content {
      subnet_id = yandex_vpc_subnet.subnet1.id
      address = target.value.network_interface[0].ip_address
    }
  }

}

resource "yandex_lb_network_load_balancer" "balancer1" {
  name = "balancer1"
  deletion_protection = "false"
  listener {
    name = "my-test-loadbalancer1"
    port = 80
    external_address_spec {
      ip_version = "ipv4"
    }
  }
  
  attached_target_group {
    target_group_id = yandex_lb_target_group.group1.id
    healthcheck {
      name = "http"
      http_options {
        port = 80
        path = "/"
      }
    }
  }
}

resource "yandex_compute_instance" "my-vm" {
  count       = 2

  name        = "my-vm-${count.index}" 
  hostname    = "my-vm-${count.index}" 
  platform_id = "standard-v3"
  zone        = "ru-central1-a" 


  resources {
    cores         = 2
    memory        = 4
    # core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu_2204_lts.image_id
      type     = "network-hdd"
      size     = 10
    }
  }

  metadata = {
    user-data          = file("./cloud-init.yml")
    serial-port-enable = 1
  }

  scheduling_policy { preemptible = true }

  network_interface {
    subnet_id          = yandex_vpc_subnet.subnet1.id
    nat                = true
  }
}


resource "local_file" "inventory" {
  content  = <<-XYZ
  
  [webservers]
  %{ for ip in yandex_compute_instance.my-vm[*].network_interface.0.nat_ip_address ~}
  ${ip}
  %{ endfor ~}

  XYZ
  filename = "./hosts.ini"
}