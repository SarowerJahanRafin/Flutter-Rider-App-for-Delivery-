import type { Metadata } from 'next'
import './globals.css'

export const metadata: Metadata = {
    title: 'Supabase Auth App',
    description: 'Authentication app with Supabase and FastAPI',
}

export default function RootLayout({
    children,
}: {
    children: React.ReactNode
}) {
    return (
        <html lang="en">
            <body>{children}</body>
        </html>
    )
}

