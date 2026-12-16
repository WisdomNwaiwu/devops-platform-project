terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
  }
}

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = "kind-devops-lab"
}

resource "kubernetes_namespace_v1" "sandbox" {
  metadata {
    name = "sandbox"
  }
}

resource "kubernetes_config_map_v1" "greeting" {
  metadata {
    name      = "greeting"
    namespace = kubernetes_namespace_v1.sandbox.metadata[0].name
  }

  data = {
    MESSAGE = "hello again"
  }
}