repo=$(git rev-parse --show-toplevel)
primary=$(cd "$(dirname "$(git rev-parse --git-common-dir)")" && pwd)
family=$(dirname "$primary")
production=0
icon=AppIconPreview
if [ -d "$repo/.git" ]; then
    production=1
    icon=AppIcon
fi
