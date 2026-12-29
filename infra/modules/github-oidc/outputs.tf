output "role_arn" {
  description = "ARN of the role the GitHub repository assumes to push images."
  value       = aws_iam_role.push.arn
}
