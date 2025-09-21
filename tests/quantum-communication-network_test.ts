import {
  Clarinet,
  Tx,
  Chain,
  Account,
  types
} from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
  name: "Quantum Key Distribution Manager: Generate quantum-safe key",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;

    let block = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'generate-quantum-key',
        [
          types.ascii("lattice"),           // Post-quantum algorithm
          types.uint(105120),              // 2 year lifetime
          types.uint(1000),                // Maximum usage count
          types.ascii("quantum-rng")       // Entropy source
        ],
        wallet1.address
      )
    ]);

    assertEquals(block.receipts.length, 1);
    assertEquals(block.height, 2);
    
    const receipt = block.receipts[0];
    receipt.result.expectOk();
    
    const keyResult = receipt.result.expectOk().expectTuple();
    assertEquals(keyResult['key-id'].length, 66); // 32 bytes + 0x prefix
    assertEquals(keyResult['strength'], types.uint(384)); // 256 + 128 bonus for lattice
  },
});

Clarinet.test({
  name: "Quantum Key Distribution Manager: Invalid key type should fail",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;

    let block = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'generate-quantum-key',
        [
          types.ascii("invalid-algorithm"), // Invalid algorithm
          types.uint(105120),
          types.uint(1000),
          types.ascii("quantum-rng")
        ],
        wallet1.address
      )
    ]);

    assertEquals(block.receipts.length, 1);
    
    const receipt = block.receipts[0];
    receipt.result.expectErr(types.uint(400)); // ERR-INVALID-PARAMETERS
  },
});

Clarinet.test({
  name: "Encrypted Message Routing System: Send encrypted message",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;
    const wallet2 = accounts.get('wallet_2')!;

    let block = chain.mineBlock([
      Tx.contractCall(
        'encrypted-message-routing-system',
        'send-encrypted-message',
        [
          types.principal(wallet2.address),           // Recipient
          types.buff(Buffer.from("Hello World")),    // Encrypted payload
          types.buff(Buffer.from("a".repeat(64), 'hex')), // 32-byte key ID
          types.uint(144),                           // 1 day expiry
          types.uint(5)                              // High priority
        ],
        wallet1.address
      )
    ]);

    assertEquals(block.receipts.length, 1);
    assertEquals(block.height, 2);
    
    const receipt = block.receipts[0];
    receipt.result.expectOk();
    
    const messageResult = receipt.result.expectOk().expectTuple();
    assertEquals(messageResult['message-id'].length, 66); // 32 bytes + 0x prefix
    assertEquals(messageResult['estimated-delivery'], types.uint(12)); // current block + 10
  },
});

Clarinet.test({
  name: "Encrypted Message Routing System: Register routing node",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;

    let block = chain.mineBlock([
      Tx.contractCall(
        'encrypted-message-routing-system',
        'register-routing-node',
        [
          types.ascii("node.example.com:8443"),  // Node address
          types.uint(10),                        // Max encryption capability
          types.ascii("North America"),          // Geographic region  
          types.bool(true)                       // Quantum channel support
        ],
        wallet1.address
      )
    ]);

    assertEquals(block.receipts.length, 1);
    assertEquals(block.height, 2);
    
    const receipt = block.receipts[0];
    receipt.result.expectOk();
    
    const nodeResult = receipt.result.expectOk().expectTuple();
    assertEquals(nodeResult['node-id'].length, 66); // 32 bytes + 0x prefix
    assertEquals(nodeResult['status'], types.ascii("registered"));
  },
});

Clarinet.test({
  name: "Encrypted Message Routing System: Invalid priority should fail",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;
    const wallet2 = accounts.get('wallet_2')!;

    let block = chain.mineBlock([
      Tx.contractCall(
        'encrypted-message-routing-system',
        'send-encrypted-message',
        [
          types.principal(wallet2.address),
          types.buff(Buffer.from("Hello World")),
          types.buff(Buffer.from("a".repeat(64), 'hex')),
          types.uint(144),
          types.uint(10) // Invalid priority (max is 5)
        ],
        wallet1.address
      )
    ]);

    assertEquals(block.receipts.length, 1);
    
    const receipt = block.receipts[0];
    receipt.result.expectErr(types.uint(400)); // ERR-INVALID-PARAMETERS
  },
});

Clarinet.test({
  name: "Quantum Key Distribution Manager: Check network stats",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;

    // First generate a key to change network stats
    let block = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'generate-quantum-key',
        [
          types.ascii("lattice"),
          types.uint(105120),
          types.uint(1000),
          types.ascii("quantum-rng")
        ],
        wallet1.address
      )
    ]);

    // Then check network stats
    let statsBlock = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'get-network-stats',
        [],
        wallet1.address
      )
    ]);

    assertEquals(statsBlock.receipts.length, 1);
    
    const receipt = statsBlock.receipts[0];
    receipt.result.expectOk();
    
    const stats = receipt.result.expectOk().expectTuple();
    assertEquals(stats['total-active-keys'], types.uint(1));
    assertEquals(stats['security-level'], types.uint(10));
    assertEquals(stats['auto-rotation-enabled'], types.bool(true));
  },
});

Clarinet.test({
  name: "Integration: Generate key and use for message distribution",
  async fn(chain: Chain, accounts: Map<string, Account>) {
    const deployer = accounts.get('deployer')!;
    const wallet1 = accounts.get('wallet_1')!;
    const wallet2 = accounts.get('wallet_2')!;

    // Step 1: Generate a quantum-safe key
    let keyBlock = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'generate-quantum-key',
        [
          types.ascii("lattice"),
          types.uint(105120),
          types.uint(1000),
          types.ascii("quantum-rng")
        ],
        wallet1.address
      )
    ]);

    const keyReceipt = keyBlock.receipts[0];
    keyReceipt.result.expectOk();
    
    const keyResult = keyReceipt.result.expectOk().expectTuple();
    const keyId = keyResult['key-id'];

    // Step 2: Initiate key distribution session
    let distributionBlock = chain.mineBlock([
      Tx.contractCall(
        'quantum-key-distribution-manager',
        'initiate-key-distribution',
        [
          types.principal(wallet2.address),    // Participant
          keyId,                               // Key ID from step 1
          types.bool(true),                    // Quantum channel
          types.ascii("post-quantum-auth")     // Authentication method
        ],
        wallet1.address
      )
    ]);

    assertEquals(distributionBlock.receipts.length, 1);
    
    const distributionReceipt = distributionBlock.receipts[0];
    distributionReceipt.result.expectOk();
    
    const sessionResult = distributionReceipt.result.expectOk().expectTuple();
    assertEquals(sessionResult['session-id'].length, 66);
    assertEquals(sessionResult['status'], types.ascii("initiated"));
  },
});