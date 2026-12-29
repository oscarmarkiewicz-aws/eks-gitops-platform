variable "region" {
  description = "AWS region"
  type        = string
  default     = "eu-west-3"
}

variable "name" {
  description = "Name of the cluster and prefix for the network resources"
  type        = string
  default     = "eks-gitops"
}

variable "kubernetes_version" {
  description = "Kubernetes version of the EKS cluster"
  type        = string
  default     = "1.37"
}

variable "azs" {
  description = "Availability Zones"
  type        = list(string)
  default     = ["eu-west-3a", "eu-west-3b"]
}

variable "vpc_cidr" {
  description = "VPC CIDR"
  type        = string
  default     = "10.20.0.0/16"
}

variable "admin_cidrs" {
  description = "CIDRs allowed to reach the public Kubernetes API endpoint"
  type        = list(string)
}
