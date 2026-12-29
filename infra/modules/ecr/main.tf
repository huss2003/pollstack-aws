resource "aws_ecr_repository" "this" {
  # checkov:skip=CKV_AWS_136:Default AES256 encryption is used; a customer KMS key adds a monthly charge.
  for_each = var.repositories

  name = "${var.name}/${each.key}"

  # A tag can never be overwritten, so a deployed tag always means the same image.
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  for_each = aws_ecr_repository.this

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep only the last ${var.keep_last_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.keep_last_images
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
