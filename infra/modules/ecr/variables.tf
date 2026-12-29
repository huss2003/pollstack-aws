variable "name" {
  description = "Repository name prefix, giving <name>/vote and so on."
  type        = string
}

variable "repositories" {
  description = "Short names of the image repositories to create."
  type        = set(string)
}

variable "keep_last_images" {
  description = "Number of most recent images each repository keeps."
  type        = number
}
