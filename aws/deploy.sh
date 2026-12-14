#!/usr/bin/env bash
# ينشر سيرفر صور ضماني على AWS: القالب (الحاوية والصلاحيات والتنبيهات) وبعده كود الدالة.
# الاستخدام:  ALERT_EMAIL=you@example.com AWS_REGION=eu-central-1 ./aws/deploy.sh
# يحتاج AWS CLI مسجّل دخول (aws configure أو aws sso login) بحساب فيه صلاحية CloudFormation و Lambda و S3 و IAM.
set -euo pipefail

: "${ALERT_EMAIL:?اكتب ALERT_EMAIL (يوصله تنبيه الأخطاء)}"
REGION="${AWS_REGION:-eu-central-1}"
STACK="damani-images"
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "▶ اختبارات الدالة"
node --test "$DIR/lambda/index.test.mjs"

echo "▶ نشر القالب في $REGION"
aws cloudformation deploy \
  --region "$REGION" \
  --stack-name "$STACK" \
  --template-file "$DIR/template.yaml" \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides "AlertEmail=$ALERT_EMAIL" \
  --no-fail-on-empty-changeset

echo "▶ رفع كود الدالة"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cp "$DIR/lambda/index.mjs" "$TMP/index.mjs"
(cd "$TMP" && zip -q -X function.zip index.mjs)
aws lambda update-function-code --region "$REGION" --function-name damani-images-presign --zip-file "fileb://$TMP/function.zip" >/dev/null
aws lambda wait function-updated --region "$REGION" --function-name damani-images-presign

URL="$(aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK" --query "Stacks[0].Outputs[?OutputKey=='FunctionUrl'].OutputValue" --output text)"

echo "▶ فحص: بدون توكن لازم يرجع 401"
CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$URL" -H 'content-type: application/json' -d '{"action":"download","name":"a.jpg"}')"
echo "   الرد: $CODE"
if [ "$CODE" = "403" ]; then
  echo "   (الرابط محجوب) نضيف صلاحية الاستدعاء عبر الرابط"
  aws lambda add-permission --region "$REGION" --function-name damani-images-presign \
    --statement-id FunctionUrlInvoke --action lambda:InvokeFunction --principal '*' --invoked-via-function-url >/dev/null
  sleep 5
  CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$URL" -H 'content-type: application/json' -d '{"action":"download","name":"a.jpg"}')"
  echo "   الرد: $CODE"
fi
[ "$CODE" = "401" ] || { echo "✗ المتوقع 401"; exit 1; }

echo
echo "✓ تم. حط هذا الرابط في lib/data/image_backup.dart (S3Config.endpoint):"
echo "  $URL"
echo "وأكّد اشتراك التنبيهات من الإيميل اللي وصلك على $ALERT_EMAIL"
