// zbcK legacy source excerpt (aacsspkt/zebec-anchor programs/zebec/src/processor/token_stream/mod.rs)
// Shows instant_token_transfer StreamedAmt guard and withdraw_state checks.

283: pub fn process_instant_token_transfer(
284:     ctx: Context<TokenInstantTransfer>,
285:     amount: u64,
286: ) ->Result<()>{
287:     let withdraw_state = &mut ctx.accounts.withdraw_data;
288:     let vault_token_account=&mut ctx.accounts.pda_account_token_account;
289:     
290:     if amount > vault_token_account.amount
291:     {
292:     return Err(ErrorCode::InsufficientFunds.into());
293:     }
294:      //vault signer seeds
295:      let bump = ctx.bumps.get("zebec_vault").unwrap().to_le_bytes();            
296:      let inner = vec![
297:          ctx.accounts.source_account.key.as_ref(),
298:          bump.as_ref(),
299:      ];
300:      let outer = vec![inner.as_slice()];
301:     // if no any stream is started allow the instant transfer w/o further checks
302:     if withdraw_state.amount ==0 
303:     {
304:      //transfering amount
305:      create_transfer_token_signed(ctx.accounts.token_program.to_account_info(), 
306:      ctx.accounts.pda_account_token_account.to_account_info(),
307:      ctx.accounts.dest_token_account.to_account_info(),
308:      ctx.accounts.zebec_vault.to_account_info(),
309:      outer.clone(),
310:      amount)?;
311:     }
312:     else
313:     {
314:      //Check remaining amount after withdrawal
315:      let vault_tokens:u64=vault_token_account.amount;
316:      let allowed_amt = vault_tokens.checked_sub(amount).ok_or(ErrorCode::NumericalOverflow)?;
317:         //if remaining amount is lesser then the required amount for stream stop making withdrawal 
318:     if allowed_amt < withdraw_state.amount {
319:         return Err(ErrorCode::StreamedAmt.into()); 
320:     }
321:     //transfering 
322:     create_transfer_token_signed(ctx.accounts.token_program.to_account_info(), 
323:     ctx.accounts.pda_account_token_account.to_account_info(),
324:     ctx.accounts.dest_token_account.to_account_info(),
325:     ctx.accounts.zebec_vault.to_account_info(),
326:     outer.clone(),
327:     amount)?;
328:     }
329:     Ok(())
330: }
331: pub fn process_send_token_directly(
332:     ctx:Context<TokenDirectTransfer>,
