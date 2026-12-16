using System;
using System.IO;
using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Authentication;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace BBCoopLanQA
{
    // One fixed-purpose rendezvous. Discovery packets never carry keys.
    public static class Rendezvous
    {
        private const int MaxFrame = 2048;
        private const int TimeoutMs = 5500;
        private static readonly UTF8Encoding Text = new UTF8Encoding(false, true);

        public static X509Certificate2 CreateCertificate()
        {
            using (RSA rsa = RSA.Create(2048))
            {
                var request = new CertificateRequest("CN=bbcoop-lan", rsa,
                    HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
                var now = DateTimeOffset.UtcNow;
                request.CertificateExtensions.Add(new X509BasicConstraintsExtension(false, false, 0, true));
                request.CertificateExtensions.Add(new X509KeyUsageExtension(
                    X509KeyUsageFlags.DigitalSignature | X509KeyUsageFlags.KeyEncipherment, true));
                using (var issued = request.CreateSelfSigned(now.AddMinutes(-2), now.AddHours(2)))
                {
                    // Schannel needs a usable temporary user key container. No trust
                    // store is changed, no key file is written by the mod, and the
                    // imported container is not marked PersistKeySet.
                    byte[] pfx = issued.Export(X509ContentType.Pfx);
                    try
                    {
#pragma warning disable SYSLIB0057
                        return new X509Certificate2(pfx, "", X509KeyStorageFlags.UserKeySet);
#pragma warning restore SYSLIB0057
                    }
                    finally { CryptographicOperations.ZeroMemory(pfx); }
                }
            }
        }

        public static string Pin(X509Certificate certificate)
        {
            return Convert.ToHexString(SHA256.HashData(certificate.GetRawCertData()));
        }

        private static SslStream Prepared(TcpClient client, RemoteCertificateValidationCallback callback)
        {
            client.ReceiveTimeout = TimeoutMs;
            client.SendTimeout = TimeoutMs;
            return new SslStream(client.GetStream(), false, callback);
        }

        public static SslStream Server(TcpClient peer, X509Certificate2 certificate)
        {
            var stream = Prepared(peer, null);
            try
            {
                using (var deadline = new CancellationTokenSource(TimeoutMs))
                {
                    stream.AuthenticateAsServerAsync(new SslServerAuthenticationOptions {
                        ServerCertificate = certificate, ClientCertificateRequired = false,
                        EnabledSslProtocols = SslProtocols.Tls12,
                        CertificateRevocationCheckMode = X509RevocationMode.NoCheck
                    }, deadline.Token).GetAwaiter().GetResult();
                }
                return stream;
            }
            catch { stream.Dispose(); throw; }
        }

        public static SslStream Client(TcpClient peer, string expectedPin)
        {
            var pin = Convert.FromHexString(expectedPin);
            if (pin.Length != 32) throw new ArgumentException("Expected SHA-256 certificate pin.");
            var stream = Prepared(peer, (sender, certificate, chain, problems) =>
                certificate != null && CryptographicOperations.FixedTimeEquals(
                    pin, SHA256.HashData(certificate.GetRawCertData())));
            try
            {
                using (var deadline = new CancellationTokenSource(TimeoutMs))
                {
                    stream.AuthenticateAsClientAsync(new SslClientAuthenticationOptions {
                        TargetHost = "bbcoop-lan", EnabledSslProtocols = SslProtocols.Tls12,
                        CertificateRevocationCheckMode = X509RevocationMode.NoCheck
                    }, deadline.Token).GetAwaiter().GetResult();
                }
                return stream;
            }
            catch { stream.Dispose(); throw; }
        }

        public static TcpClient Connect(IPAddress local, IPAddress peer, int port)
        {
            var tcp = new TcpClient(new IPEndPoint(local, 0));
            try
            {
                using (var deadline = new CancellationTokenSource(TimeoutMs))
                    tcp.ConnectAsync(peer, port, deadline.Token).GetAwaiter().GetResult();
                return tcp;
            }
            catch { tcp.Dispose(); throw; }
        }

        // Integration probe only: fixed loopback endpoints, memory-only credentials.
        // Returns a grant to the caller, which must not display it.
        public static string LoopbackFixture(string world, string room, string build)
        {
            if (Convert.FromHexString(world).Length != 32 ||
                Convert.FromHexString(room).Length != 16 ||
                Convert.FromHexString(build).Length != 32)
                throw new ArgumentException("Expected a hashed test world and fixed session identifiers.");
            string boot = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
            string game = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
            string hello = $"BBLAN-REQUEST1;room={room};build={build}";
            string grant = $"BBLAN-GRANT1;room={room};build={build};world={world};bootstrap={boot};session={game}";
            string ack = $"BBLAN-ACK1;room={room}";
            return ExchangeLoopbackFixture(hello, grant, ack);
        }

        public static string LoopbackResumeFixture(string world, string room, string build,
                                                   string previous, string snapshot, string guestSaveHash)
        {
            if (Convert.FromHexString(world).Length != 32 || Convert.FromHexString(build).Length != 32 ||
                Convert.FromHexString(room).Length != 16 || Convert.FromHexString(previous).Length != 16 ||
                Convert.FromHexString(guestSaveHash).Length != 32 || snapshot.Length > 180)
                throw new ArgumentException("Expected tagged loopback checkpoint details.");
            string key = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
            string frontier = Convert.ToHexString(Text.GetBytes(snapshot));
            string hello = $"BBLAN-REQUEST1;room={room};build={build}";
            string grant = $"BBLAN-RESUME1;room={room};build={build};old={previous};world={world};frontier={frontier};key={key}";
            string ack = $"BBLAN-RESUME-ACK1;room={room};save={guestSaveHash}";
            return ExchangeLoopbackFixture(hello, grant, ack);
        }

        private static string ExchangeLoopbackFixture(string hello, string grant, string ack)
        {
            using (var certificate = CreateCertificate())
            {
                var listener = new TcpListener(IPAddress.Loopback, 0);
                listener.Start(1);
                int port = ((IPEndPoint)listener.LocalEndpoint).Port;
                var host = Task.Run(() =>
                {
                    using (var peer = listener.AcceptTcpClient())
                    using (var stream = Server(peer, certificate))
                    {
                        if (Read(stream) != hello) throw new IOException("Fixture request mismatch.");
                        Write(stream, grant);
                        if (Read(stream) != ack) throw new IOException("Fixture acknowledgement mismatch.");
                    }
                });
                try
                {
                    using (var tcp = Connect(IPAddress.Parse("127.0.0.2"), IPAddress.Loopback, port))
                    using (var stream = Client(tcp, Pin(certificate)))
                    {
                        Write(stream, hello);
                        string reply = Read(stream);
                        if (reply != grant) throw new IOException("Fixture response mismatch.");
                        Write(stream, ack);
                        host.GetAwaiter().GetResult();
                        return reply;
                    }
                }
                finally
                {
                    listener.Stop();
                    try { host.GetAwaiter().GetResult(); } catch { }
                }
            }
        }

        private static void ReadFully(Stream stream, byte[] buffer)
        {
            var offset = 0;
            while (offset < buffer.Length)
            {
                int read = stream.Read(buffer, offset, buffer.Length - offset);
                if (read == 0) throw new EndOfStreamException("Truncated rendezvous frame.");
                offset += read;
            }
        }

        public static string Read(Stream stream)
        {
            var header = new byte[2];
            ReadFully(stream, header);
            int size = (header[0] << 8) | header[1];
            if (size == 0 || size > MaxFrame) throw new IOException("Invalid rendezvous frame size.");
            var payload = new byte[size];
            ReadFully(stream, payload);
            return Text.GetString(payload);
        }

        public static void Write(Stream stream, string value)
        {
            var payload = Text.GetBytes(value);
            if (payload.Length == 0 || payload.Length > MaxFrame)
                throw new IOException("Invalid rendezvous response size.");
            byte[] header = { (byte)(payload.Length >> 8), (byte)payload.Length };
            stream.Write(header, 0, header.Length);
            stream.Write(payload, 0, payload.Length);
            stream.Flush();
        }
    }
}
