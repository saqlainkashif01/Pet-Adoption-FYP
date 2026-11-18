const {donor}= require("./donor.schema");
module.exports ={
    addDonorValdation:async(req,res,next)=>
        {
            const value= await donor.validate(req.body);
            if(value.error)
            {
                res.status(400).json(
                    {
                        success: false,
                        responseStatusCode: 400,
                        message: value.error.details[0].message
                    }
                )
            }else{
                next();
            }
        }
}