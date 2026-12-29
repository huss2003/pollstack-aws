locals {
  name         = "${var.project}-${var.environment}"
  cluster_name = local.name

  # Named explicitly so the subnet layout cannot shift if the region gains a zone.
  azs = coalesce(var.availability_zones, ["${var.region}a", "${var.region}b"])

  # The three images built from the pollstack repository.
  images = ["vote", "worker", "result"]
}

module "network" {
  source = "./modules/network"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  availability_zones = local.azs
  cluster_name       = local.cluster_name
}

module "ecr" {
  source = "./modules/ecr"

  name             = var.project
  repositories     = toset(local.images)
  keep_last_images = var.ecr_keep_last_images
}

module "eks" {
  source = "./modules/eks"

  cluster_name                 = local.cluster_name
  kubernetes_version           = var.kubernetes_version
  public_subnet_ids            = module.network.public_subnet_ids
  private_subnet_ids           = module.network.private_subnet_ids
  endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs
  node_instance_types          = var.node_instance_types
  node_count                   = var.node_count
  admin_principal_arns         = var.cluster_admin_principal_arns
}

module "github_oidc" {
  source = "./modules/github-oidc"

  name                = local.name
  github_repository   = var.github_repository
  github_branch       = var.github_branch
  ecr_repository_arns = values(module.ecr.repository_arns)
}
