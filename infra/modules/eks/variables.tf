variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for the control plane and nodes."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnets, given to the control plane so it can place load balancers."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Private subnets for the control plane network interfaces and the nodes."
  type        = list(string)
}

variable "endpoint_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public Kubernetes API endpoint."
  type        = list(string)
}

variable "node_instance_types" {
  description = "Instance types for the managed node group."
  type        = list(string)
}

variable "node_count" {
  description = "Number of nodes in the managed node group."
  type        = number
}

variable "admin_principal_arns" {
  description = "IAM principals granted cluster admin in addition to the identity that creates the cluster."
  type        = list(string)
}
