variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC. Four /20-sized subnets are carved from a /16."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name, used in the subnet discovery tags."
  type        = string
}

variable "availability_zones" {
  description = "The two availability zones to spread the subnets across."
  type        = list(string)
}
