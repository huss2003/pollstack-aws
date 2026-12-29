#!/usr/bin/env bash
# Lists resources in one region that are still billed after a destroy.
# Read-only: it only runs describe and list calls.
#
# Usage: scripts/destroy-check.sh [region] [project]
set -euo pipefail

REGION="${1:-${AWS_REGION:-ap-south-1}}"
PROJECT="${2:-pollstack}"

command -v aws >/dev/null || { echo "aws CLI not found" >&2; exit 2; }

found=0

# check <title> <aws cli arguments...>
# Prints the title and whatever the query returns, one item per line.
check() {
  local title="$1"
  shift
  local out
  out="$(aws --region "$REGION" --output text "$@" | tr '\t' '\n' | sed '/^$/d;/^None$/d')"
  if [[ -n "$out" ]]; then
    found=1
    printf '\n[still there] %s\n' "$title"
    printf '%s\n' "$out" | sed 's/^/  /'
  else
    printf '[clear]       %s\n' "$title"
  fi
}

echo "Region: $REGION   Project tag: $PROJECT"

check "EKS clusters (control plane, billed per hour)" \
  eks list-clusters --query 'clusters[]'

check "NAT gateways (billed per hour and per GB)" \
  ec2 describe-nat-gateways \
  --filter Name=state,Values=pending,available,deleting \
  --query 'NatGateways[].NatGatewayId'

check "EC2 instances not terminated (nodes)" \
  ec2 describe-instances \
  --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId'

check "Elastic IPs (billed whether attached or not)" \
  ec2 describe-addresses --query 'Addresses[].AllocationId'

check "Load balancers (created by Kubernetes Services, not by Terraform)" \
  elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'

check "Classic load balancers" \
  elb describe-load-balancers --query 'LoadBalancerDescriptions[].LoadBalancerName'

check "EBS volumes (left behind by PersistentVolumeClaims)" \
  ec2 describe-volumes --query 'Volumes[].VolumeId'

check "ECR repositories for $PROJECT (billed per GB stored)" \
  ecr describe-repositories \
  --query "repositories[?starts_with(repositoryName, '${PROJECT}/')].repositoryName"

check "CloudWatch log groups for EKS (billed per GB stored)" \
  logs describe-log-groups --log-group-name-prefix /aws/eks/ \
  --query 'logGroups[].logGroupName'

echo
echo "Not checked: the state bucket from bootstrap/. It is kept on purpose and"
echo "is billed per GB stored. Delete it by hand once you no longer need the state."

if [[ "$found" -eq 1 ]]; then
  echo
  echo "Some billed resources remain in $REGION. Review the list above."
  exit 1
fi

echo
echo "Nothing billed was found in $REGION."
