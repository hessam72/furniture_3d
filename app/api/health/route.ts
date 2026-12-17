/** Liveness probe for the container HEALTHCHECK. @see Dockerfile */
export const dynamic = 'force-dynamic'

export function GET() {
  return Response.json({ status: 'ok' })
}
