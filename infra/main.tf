module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = var.name
  cidr = var.vpc_cidr
  azs  = var.azs

  public_subnets  = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 8, i + 1)]
  private_subnets = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 8, i + 11)]

  # One NAT Gateway for both AZs: cheaper, no AZ redundancy
  enable_nat_gateway = true
  single_nat_gateway = true

  # EKS finds the subnets for load balancers by these tags
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.31.0"

  name               = var.name
  kubernetes_version = var.kubernetes_version

  # Auto Mode: nodes, block storage and load balancers are managed by EKS
  compute_config = {
    enabled    = true
    node_pools = ["general-purpose"]
  }

  # Access entries only, no aws-auth ConfigMap
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = true

  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.admin_cidrs

  # Short-lived cluster: default envelope encryption with an AWS owned key, no control plane logs
  create_kms_key              = false
  encryption_config           = null
  enabled_log_types           = []
  create_cloudwatch_log_group = false

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets
}

resource "aws_ecr_repository" "app" {
  name                 = "eks-gitops-app"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}
