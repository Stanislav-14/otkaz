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

data "yandex_iam_service_account" "load-balancer" {
  service_account_id = "ajeu69pqnmflv470jiti"
}

# data "yandex_resourcemanager_folder_iam_member" "compute-editor" {
#   folder_id = var.folder_id
#   role      = "compute.editor"
#   member    = "serviceAccount:${yandex_iam_service_account.load-balancer.id}"
# }

# resource "yandex_resourcemanager_folder_iam_member" "load-balancer-editor" {
#   folder_id = var.folder_id
#   role      = "load-balancer.editor"
#   member    = "serviceAccount:${yandex_iam_service_account.load-balancer.id}"
# }

resource "yandex_compute_instance_group" "my-instance-group-1" {
  name                = "my-instance-group-1"
  folder_id           = var.folder_id
  service_account_id  = "${data.yandex_iam_service_account.load-balancer.id}"
  deletion_protection = "false"
  instance_template {
    platform_id = "standard-v3"
    resources {
      memory = 4
      cores  = 2
    }

    boot_disk {
      mode = "READ_WRITE"
      initialize_params {
      image_id = data.yandex_compute_image.ubuntu_2204_lts.image_id
      type     = "network-hdd"
      size     = 10
      }
    }

    network_interface {
      network_id         = "${yandex_vpc_network.network1.id}"
      subnet_ids         = ["${yandex_vpc_subnet.subnet1.id}"]
      nat                = true
    }

    metadata = {
    # user-data          = file("./cloud-init.yml")
    serial-port-enable = 1
    user-data          = file("./install-nginx.yml")
    }
  }

  scale_policy {
    fixed_scale {
      size = 2
    }
  }

  allocation_policy {
    zones = ["ru-central1-a"]
  }

  deploy_policy {
    max_unavailable = 1
    max_expansion   = 0
  }

  load_balancer {
    target_group_name        = "group1"
    target_group_description = "Целевая группа Network Load Balancer"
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
    target_group_id = yandex_compute_instance_group.my-instance-group-1.load_balancer.0.target_group_id
    healthcheck {
      name = "http"
      http_options {
        port = 80
        path = "/"
      }
    }
  }
}




