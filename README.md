This is a [Next.js](https://nextjs.org) project bootstrapped with [`create-next-app`](https://nextjs.org/docs/app/api-reference/cli/create-next-app).

## Getting Started

First, run the development server:

```bash
npm run dev
# or
yarn dev
# or
pnpm dev
# or
bun dev
```

Open [http://localhost:3000](http://localhost:3000) with your browser to see the result.

You can start editing the page by modifying `app/page.tsx`. The page auto-updates as you edit the file.

This project uses [`next/font`](https://nextjs.org/docs/app/building-your-application/optimizing/fonts) to automatically optimize and load [Geist](https://vercel.com/font), a new font family for Vercel.

## Hosting

The site can run on ECS Fargate behind a load balancer, or on Lambda behind CloudFront. Both use the same Docker image, database, asset bucket and login, so they can run side by side. Three values in `infrastructure/environments/prod/terraform.tfvars` choose what exists:

| Variable | Meaning |
|---|---|
| `lambda_image_tag` | Commit SHA of the image used to create the Lambda function. Empty means no Lambda or CloudFront. |
| `dns_target` | `alb` or `cloudfront`: where the domain points. |
| `enable_ecs` | Whether ECS, the load balancer, the VPC and the Secrets Manager secrets exist. |

Run Terraform from `infrastructure/`, and read each plan before approving it:

```bash
terraform init -backend-config=environments/prod/backend.tfvars
terraform apply -var-file=environments/prod/terraform.tfvars
```

### Moving from ECS to Lambda

1. **Apply with the default values.** Expect 3 to add, 3 to change, 0 to destroy. This restores the GitHub Actions login and adds an ECR policy that keeps the 10 newest images.
2. **Merge to `main`.** CI builds an image that also runs on Lambda and deploys it to ECS as usual. Only images built from this point on work on Lambda.
3. **Create the Lambda site.** Set `lambda_image_tag` to that commit's full SHA and apply. Expect 0 to destroy. The domain still points to ECS.
4. **Turn on Lambda deploys.** Set the GitHub repository variable `LAMBDA_FUNCTION_NAME` to `terraform output -raw lambda_function_name`.
5. **Test** on `terraform output -raw cloudfront_url`: public pages, contact form, login and logout, editing each admin section, and image, badge and resume uploads. This uses the live database and bucket, so changes are real.
6. **Switch the domain.** Set `dns_target = "cloudfront"` and apply. To roll back, set it to `alb` and apply.
7. **Remove ECS** after a few stable days. Set the GitHub repository variable `DEPLOY_ECS` to `false`, then `enable_ecs = false`, and apply. Costs only drop at this step. Expect 35 to destroy, all in the `compute`, `networking` and `secrets` modules.

### Notes

- Pages, admin and API responses are never cached by CloudFront. Only build files and optimized images are.
- The function URL returns 403 unless the request came through CloudFront.
- A scheduled event calls the function every 5 minutes to keep one instance warm. Its 403 response is expected.
- `Failed to update prerender cache` in the Lambda logs is harmless: the filesystem is read-only, so the page is kept in memory instead.

## Learn More

To learn more about Next.js, take a look at the following resources:

- [Next.js Documentation](https://nextjs.org/docs) - learn about Next.js features and API.
- [Learn Next.js](https://nextjs.org/learn) - an interactive Next.js tutorial.

You can check out [the Next.js GitHub repository](https://github.com/vercel/next.js) - your feedback and contributions are welcome!

## Deploy on Vercel

The easiest way to deploy your Next.js app is to use the [Vercel Platform](https://vercel.com/new?utm_medium=default-template&filter=next.js&utm_source=create-next-app&utm_campaign=create-next-app-readme) from the creators of Next.js.

Check out our [Next.js deployment documentation](https://nextjs.org/docs/app/building-your-application/deploying) for more details.
