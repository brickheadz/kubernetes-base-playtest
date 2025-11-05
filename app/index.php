<?php
// Get instance ID (hostname)
$instanceId = gethostname();

// Get format from query parameter (default: html)
$format = isset($_GET['format']) ? strtolower($_GET['format']) : 'html';

// Get database credentials from environment variables
$dbHost = getenv('DB_HOST');
$dbName = getenv('DB_NAME');
$dbUser = getenv('DB_USER');
$dbPass = getenv('DB_PASSWORD');

// Get Redis credentials from environment variables
$redisHost = getenv('REDIS_HOST');
$redisPassword = getenv('REDIS_PASSWORD');

$data = [
    'instance_id' => $instanceId,
    'timestamp' => date('Y-m-d H:i:s'),
    'mysql' => [],
    'redis' => []
];

// Test MySQL connection
try {
    $pdo = new PDO("mysql:host=$dbHost;dbname=$dbName", $dbUser, $dbPass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    
    // Create test table if not exists
    $pdo->exec("CREATE TABLE IF NOT EXISTS health_check (
        id INT AUTO_INCREMENT PRIMARY KEY,
        instance_id VARCHAR(255),
        check_time DATETIME
    )");
    
    // Insert a record
    $stmt = $pdo->prepare("INSERT INTO health_check (instance_id, check_time) VALUES (?, NOW())");
    $stmt->execute([$instanceId]);
    
    // Get last 5 records
    $stmt = $pdo->query("SELECT * FROM health_check ORDER BY id DESC LIMIT 5");
    $records = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    // Get MySQL version
    $version = $pdo->query("SELECT VERSION() as version")->fetch(PDO::FETCH_ASSOC);
    
    $data['mysql'] = [
        'status' => 'connected',
        'host' => $dbHost,
        'database' => $dbName,
        'version' => $version['version'],
        'recent_checks' => $records
    ];
} catch (PDOException $e) {
    $data['mysql'] = [
        'status' => 'error',
        'message' => $e->getMessage()
    ];
}

// Test Redis connection
try {
    $redis = new Redis();
    $redis->connect($redisHost, 6379);
    $redis->auth($redisPassword);
    
    // Set a test value
    $testKey = "health_check:" . $instanceId . ":" . time();
    $redis->set($testKey, json_encode([
        'instance_id' => $instanceId,
        'timestamp' => time()
    ]), 3600); // Expire after 1 hour
    
    // Get the value back
    $testValue = $redis->get($testKey);
    
    // Get Redis info
    $redisInfo = $redis->info('server');
    
    // Get all health check keys
    $keys = $redis->keys("health_check:*");
    $recentChecks = [];
    foreach (array_slice($keys, -5) as $key) {
        $value = $redis->get($key);
        if ($value) {
            $recentChecks[] = json_decode($value, true);
        }
    }
    
    $data['redis'] = [
        'status' => 'connected',
        'host' => $redisHost,
        'version' => $redisInfo['redis_version'] ?? 'unknown',
        'test_key' => $testKey,
        'test_value' => json_decode($testValue, true),
        'recent_checks' => $recentChecks
    ];
} catch (Exception $e) {
    $data['redis'] = [
        'status' => 'error',
        'message' => $e->getMessage()
    ];
}

// Output based on format
if ($format === 'json') {
    header('Content-Type: application/json');
    echo json_encode($data, JSON_PRETTY_PRINT);
} else {
    // HTML output
    ?>
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>PHP Hello World - <?php echo htmlspecialchars($instanceId); ?></title>
        <style>
            body {
                font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                max-width: 1200px;
                margin: 0 auto;
                padding: 20px;
                background-color: #f5f5f5;
            }
            .container {
                background: white;
                padding: 30px;
                border-radius: 10px;
                box-shadow: 0 2px 10px rgba(0,0,0,0.1);
            }
            h1 {
                color: #333;
                border-bottom: 3px solid #4CAF50;
                padding-bottom: 10px;
            }
            h2 {
                color: #666;
                margin-top: 30px;
            }
            .status {
                display: inline-block;
                padding: 5px 15px;
                border-radius: 5px;
                font-weight: bold;
                margin-left: 10px;
            }
            .status.success {
                background-color: #4CAF50;
                color: white;
            }
            .status.error {
                background-color: #f44336;
                color: white;
            }
            .info-box {
                background-color: #f9f9f9;
                border-left: 4px solid #2196F3;
                padding: 15px;
                margin: 15px 0;
            }
            table {
                width: 100%;
                border-collapse: collapse;
                margin: 15px 0;
            }
            th, td {
                padding: 12px;
                text-align: left;
                border-bottom: 1px solid #ddd;
            }
            th {
                background-color: #4CAF50;
                color: white;
            }
            tr:hover {
                background-color: #f5f5f5;
            }
            .instance-id {
                font-size: 1.2em;
                color: #2196F3;
                font-weight: bold;
            }
            .timestamp {
                color: #999;
                font-size: 0.9em;
            }
            .format-links {
                margin: 20px 0;
            }
            .format-links a {
                margin-right: 15px;
                color: #2196F3;
                text-decoration: none;
            }
            .format-links a:hover {
                text-decoration: underline;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>🚀 PHP Hello World</h1>
            
            <div class="info-box">
                <strong>Instance ID:</strong> <span class="instance-id"><?php echo htmlspecialchars($instanceId); ?></span><br>
                <strong>Timestamp:</strong> <span class="timestamp"><?php echo htmlspecialchars($data['timestamp']); ?></span>
            </div>

            <div class="format-links">
                <strong>View as:</strong>
                <a href="?format=html">HTML</a>
                <a href="?format=json">JSON</a>
            </div>

            <h2>
                MySQL Connection
                <span class="status <?php echo $data['mysql']['status'] === 'connected' ? 'success' : 'error'; ?>">
                    <?php echo strtoupper($data['mysql']['status']); ?>
                </span>
            </h2>
            
            <?php if ($data['mysql']['status'] === 'connected'): ?>
                <div class="info-box">
                    <strong>Host:</strong> <?php echo htmlspecialchars($data['mysql']['host']); ?><br>
                    <strong>Database:</strong> <?php echo htmlspecialchars($data['mysql']['database']); ?><br>
                    <strong>Version:</strong> <?php echo htmlspecialchars($data['mysql']['version']); ?>
                </div>

                <h3>Recent Health Checks</h3>
                <table>
                    <thead>
                        <tr>
                            <th>ID</th>
                            <th>Instance ID</th>
                            <th>Check Time</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($data['mysql']['recent_checks'] as $record): ?>
                            <tr>
                                <td><?php echo htmlspecialchars($record['id']); ?></td>
                                <td><?php echo htmlspecialchars($record['instance_id']); ?></td>
                                <td><?php echo htmlspecialchars($record['check_time']); ?></td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            <?php else: ?>
                <div class="info-box" style="border-left-color: #f44336;">
                    <strong>Error:</strong> <?php echo htmlspecialchars($data['mysql']['message']); ?>
                </div>
            <?php endif; ?>

            <h2>
                Redis Connection
                <span class="status <?php echo $data['redis']['status'] === 'connected' ? 'success' : 'error'; ?>">
                    <?php echo strtoupper($data['redis']['status']); ?>
                </span>
            </h2>
            
            <?php if ($data['redis']['status'] === 'connected'): ?>
                <div class="info-box">
                    <strong>Host:</strong> <?php echo htmlspecialchars($data['redis']['host']); ?><br>
                    <strong>Version:</strong> <?php echo htmlspecialchars($data['redis']['version']); ?><br>
                    <strong>Test Key:</strong> <?php echo htmlspecialchars($data['redis']['test_key']); ?>
                </div>

                <h3>Recent Health Checks in Redis</h3>
                <table>
                    <thead>
                        <tr>
                            <th>Instance ID</th>
                            <th>Timestamp</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($data['redis']['recent_checks'] as $check): ?>
                            <tr>
                                <td><?php echo htmlspecialchars($check['instance_id']); ?></td>
                                <td><?php echo date('Y-m-d H:i:s', $check['timestamp']); ?></td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            <?php else: ?>
                <div class="info-box" style="border-left-color: #f44336;">
                    <strong>Error:</strong> <?php echo htmlspecialchars($data['redis']['message']); ?>
                </div>
            <?php endif; ?>
        </div>
    </body>
    </html>
    <?php
}
?>
