/** @type {import('next').NextConfig} */
const nextConfig = {
  output: 'standalone',
  reactStrictMode: false,

  eslint: {
    ignoreDuringBuilds: true,
  },

  typescript: {
    ignoreBuildErrors: true,
  },

  images: {
    unoptimized: true,
    remotePatterns: [
      { protocol: 'http',  hostname: '**' },
      { protocol: 'https', hostname: '**' },
    ],
  },

  env: {
    API_URL:                process.env.API_URL                || 'http://backend:8000',
    NEXT_PUBLIC_API_URL:    process.env.NEXT_PUBLIC_API_URL    || 'http://localhost:8000',
    NEXT_PUBLIC_SITE_URL:   process.env.NEXT_PUBLIC_SITE_URL   || 'http://localhost:3000',
  },

  // Отключаем source maps в продакшене (уменьшает размер сборки)
  productionBrowserSourceMaps: false,

  // Webpack конфиг — отключаем проблемные оптимизации
  webpack: (config, { isServer }) => {
    if (!isServer) {
      config.resolve.fallback = {
        ...config.resolve.fallback,
        fs: false,
        net: false,
        tls: false,
      };
    }
    return config;
  },
};

module.exports = nextConfig;