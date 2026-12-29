output "region" {
  description = "Region the stack is deployed in."
  value       = var.region
}

output "cluster_name" {
  description = "Name of the EKS cluster, for aws eks update-kubeconfig."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "URL of the Kubernetes API server."
  value       = module.eks.cluster_endpoint
}

output "ecr_repository_urls" {
  description = "Map of image name to ECR repository URL."
  value       = module.ecr.repository_urls
}

output "github_actions_role_arn" {
  description = "ARN of the role the app repository assumes to push images."
  value       = module.github_oidc.role_arn
}

output "eks_oidc_provider_arn" {
  description = "ARN of the cluster's IAM OIDC provider, for IAM roles for service accounts."
  value       = module.eks.oidc_provider_arn
}
