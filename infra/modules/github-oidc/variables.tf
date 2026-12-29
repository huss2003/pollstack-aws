variable "name" {
  description = "Prefix for the IAM role and policy names."
  type        = string
}

variable "github_repository" {
  description = "The one repository allowed to assume the role, as owner/name."
  type        = string
}

variable "github_branch" {
  description = "Branch whose workflow runs may assume the role."
  type        = string
}

variable "ecr_repository_arns" {
  description = "ARNs of the ECR repositories the role may push to."
  type        = list(string)
}
