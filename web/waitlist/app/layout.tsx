import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'TugTog — Second-Hand CD & Vinyl Marketplace Waitlist',
  description: 'Join the waitlist for TugTog. High-velocity listing, Goldmine condition grading, automated local shipping, and video-enforced escrow protection for physical music media.',
  keywords: ['vinyl marketplace', 'cd collector', 'second hand vinyl', 'discogs', 'philippines vinyl', 'music marketplace'],
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en" className="dark">
      <body className="bg-brand-bgDark text-zinc-50 antialiased min-h-screen selection:bg-brand-primary selection:text-white">
        {children}
      </body>
    </html>
  );
}
