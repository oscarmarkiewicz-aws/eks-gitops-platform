output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_version" {
  value = module.eks.cluster_version
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "region" {
  value = var.region
}

output "vpc_id" {
  value = module.vpc.vpc_id
}
